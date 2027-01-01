# frozen_string_literal: true
require 'sketchup.rb'
require 'json'
require 'digest'
require 'base64'
require 'net/http'
require 'uri'
require 'fileutils'

module TKNT
  module Tooi
    ROOT = File.expand_path(__dir__).freeze unless const_defined?(:ROOT)
    MODULES_DIR = File.join(ROOT, 'modules').freeze
    UI_DIR = File.join(ROOT, 'ui').freeze
    ICON_DIR = File.join(ROOT, 'icons').freeze
    UPDATE_MANIFEST = 'https://raw.githubusercontent.com/tuanboidoi29-ai/TKNT_TOOIL/main/updates/manifest.json'.freeze
    CORE_VERSION = '1.1.3'.freeze
    @commands ||= {}
    @handlers ||= {}
    @tools ||= {}

    class << self
      def log(message)
        puts("[TKNT_Tooi] #{message}")
      rescue StandardError
        nil
      end

      def register_tool(id:, title:, icon:, tooltip: nil, category: 'Chung', settings: {}, &block)
        key = id.to_s
        raise ArgumentError, 'Tool id is required' if key.empty?
        raise ArgumentError, 'Tool handler block is required' unless block
        command = UI::Command.new(title.to_s, &block)
        command.tooltip = tooltip || title.to_s
        command.status_bar_text = tooltip || title.to_s
        command.small_icon = icon if icon && File.file?(icon)
        command.large_icon = icon if icon && File.file?(icon)
        @commands[key] = command
        @handlers[key] = block
        install_tool_command(command)
        icon_data = nil
        if icon && File.file?(icon)
          icon_data = "data:image/png;base64,#{Base64.strict_encode64(File.binread(icon))}"
        end
        @tools[key] = { 'id' => key, 'title' => title.to_s,
                        'settings' => settings, 'category' => category.to_s }
        refresh_home if @home_dialog && @home_dialog.visible?
        command
      end

      def install_tool_command(command)
        @toolbars ||= {}
        return if @toolbars[command.menu_text]
        @tool_toolbar ||= UI::Toolbar.new('TKNT_Tooi - Công cụ')
        @tool_toolbar.add_item(command)
        @tool_toolbar.show
        @toolbars[command.menu_text] = true
      rescue StandardError => e
        log("Toolbar tool install: #{e.message}")
      end

      def save_tool_setting(id, key, value)
        tool = @tools[id.to_s]
        definition = tool && tool['settings'][key.to_s]
        return false unless definition
        type = definition['type'].to_s
        parsed = type == 'number' ? Float(value) : value.to_s
        min = definition['min']
        max = definition['max']
        raise 'Giá trị ngoài giới hạn cho phép.' if type == 'number' && ((min && parsed < min.to_f) || (max && parsed > max.to_f))
        Sketchup.write_default('TKNT_Tooi', "#{id}.#{key}", parsed)
        refresh_home
        true
      rescue StandardError => e
        UI.messagebox("Không lưu được thông số: #{e.message}")
        false
      end

      def tools_payload
        payload = @tools.values.map do |tool|
          settings = (tool['settings'] || {}).each_with_object({}) do |(key, definition), result|
            result[key] = definition.merge('value' => Sketchup.read_default('TKNT_Tooi', "#{tool['id']}.#{key}", definition['default']))
          end
          tool.merge('settings' => settings)
        end
        JSON.generate(payload)
      end

      def refresh_home
        return unless @home_dialog
        @home_dialog.execute_script("window.TKNT && window.TKNT.render(#{tools_payload});")
      rescue StandardError => e
        log("UI refresh: #{e.message}")
      end

      def run_tool(id)
        handler = @handlers[id.to_s]
        handler ? handler.call : log("Tool not found: #{id}")
      rescue StandardError => e
        log("Tool execution failed #{id}: #{e.class}: #{e.message}")
        UI.messagebox("TKNT_Tooi: #{e.message}")
      end

      def load_modules
        Dir.glob(File.join(MODULES_DIR, '*.rb')).sort.each do |file|
          begin
            load file
          rescue StandardError => e
            log("Module load error #{File.basename(file)}: #{e.class}: #{e.message}")
          end
        end
      end

      def open_home
        ensure_home_dialog
        @home_dialog.show
        refresh_home
      end

      def ensure_home_dialog
        return if @home_dialog
        @home_dialog = UI::HtmlDialog.new(
          dialog_title: 'TKNT_Tooi', preferences_key: 'TKNT_Tooi_Home',
          scrollable: true, resizable: true, width: 920, height: 680,
          min_width: 640, min_height: 480, style: UI::HtmlDialog::STYLE_DIALOG
        )
        @home_dialog.set_file(File.join(UI_DIR, 'index.html'))
        @home_dialog.add_action_callback('tknt_ready') { |_ctx| refresh_home }
        @home_dialog.add_action_callback('tknt_run_tool') { |_ctx, id| run_tool(id) }
        @home_dialog.add_action_callback('tknt_update_check') { |_ctx| check_updates(true) }
        @home_dialog.add_action_callback('tknt_save_setting') { |_ctx, id, key, value| save_tool_setting(id, key, value) }
      end

      def install_toolbar
        return if @toolbar_installed
        command = UI::Command.new('TKNT_Tooi') { open_home }
        command.tooltip = 'Mở giao diện TKNT_Tooi'
        icon = File.join(ICON_DIR, 'tknt_main.png')
        if File.file?(icon)
          command.small_icon = icon
          command.large_icon = icon
        end
        @toolbar = UI::Toolbar.new('TKNT_Tooi')
        @toolbar.add_item(command)
        @toolbar.restore
        UI.menu('Extensions').add_item(command)
        @toolbar_installed = true
      end

      def fetch_bytes(url, redirects = 0)
        raise 'Too many redirects' if redirects > 3
        uri = URI.parse(url)
        raise 'HTTPS required' unless uri.scheme == 'https'
        response = Net::HTTP.start(uri.host, uri.port, use_ssl: true,
                                   open_timeout: 8, read_timeout: 15) { |http| http.get(uri.request_uri) }
        return response.body if response.is_a?(Net::HTTPSuccess)
        return fetch_bytes(URI.join(url, response['location']).to_s, redirects + 1) if response.is_a?(Net::HTTPRedirection) && response['location']
        nil
      end

      def check_updates(show_message = false)
        raw = fetch_bytes(UPDATE_MANIFEST)
        manifest = raw && JSON.parse(raw)
        raise 'Manifest không hợp lệ' unless manifest.is_a?(Hash) && manifest['modules'].is_a?(Array)
        changed = 0
        manifest['modules'].each do |item|
          next unless item.is_a?(Hash)
          filename, url, expected = item.values_at('file', 'url', 'sha256').map(&:to_s)
          next unless filename.match?(/\A[\p{L}\p{N}_-]+\.rb\z/u)
          next unless url.start_with?('https://raw.githubusercontent.com/tuanboidoi29-ai/TKNT_TOOIL/')
          next unless expected.match?(/\A[0-9a-f]{64}\z/i)
          target = File.join(MODULES_DIR, filename)
          next if File.file?(target) && Digest::SHA256.file(target).hexdigest == expected.downcase
          bytes = fetch_bytes(url)
          next unless bytes && Digest::SHA256.hexdigest(bytes) == expected.downcase
          FileUtils.mkdir_p(MODULES_DIR)
          temp = target + '.download'
          File.binwrite(temp, bytes)
          File.rename(temp, target)
          changed += 1
        rescue StandardError => e
          log("Module update failed: #{e.message}")
        end
        reload_modules if changed.positive?
        UI.messagebox(changed.positive? ? "Đã cập nhật #{changed} module." : "Không có module mới. Phiên bản lõi: #{CORE_VERSION}. Nếu cần nâng cấp hệ thống, hãy cài RBZ mới từ GitHub Releases.") if show_message
        changed.positive?
      rescue StandardError => e
        log("Update check failed: #{e.class}: #{e.message}")
        UI.messagebox("Lỗi cập nhật: #{e.message}") if show_message
        false
      end

      def reload_modules
        @commands.clear
        @handlers.clear
        @tools.clear
        load_modules
        refresh_home
        true
      end
    end

    load_modules
    install_toolbar
    log("Loaded core #{CORE_VERSION}")
  end
end
