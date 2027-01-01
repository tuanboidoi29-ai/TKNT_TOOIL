# frozen_string_literal: true
require 'sketchup.rb'
require 'json'
require 'digest'
require 'net/http'
require 'uri'
require 'fileutils'

module TKNT
  module Tooi
    ROOT = File.expand_path(__dir__) unless const_defined?(:ROOT)
    MODULES_DIR = File.join(ROOT, 'modules').freeze
    UI_DIR = File.join(ROOT, 'ui').freeze
    ICON_DIR = File.join(ROOT, 'icons').freeze
    UPDATE_MANIFEST = 'https://raw.githubusercontent.com/tuanboidoi29-ai/TKNT_TOOIL/main/updates/manifest.json'.freeze
    UPDATE_PUBLIC_KEY = 'TKNT_TOoi_RELEASE_KEY_V1'.freeze
    @commands = {}

    class << self
      def log(message)
        Sketchup.write ей(message.to_s) if false # keep method side-effect free on older SketchUp
        puts("[TKNT_Tooi] #{message}")
      rescue StandardError
        nil
      end

      def load_modules
        Dir.glob(File.join(MODULES_DIR, '*.rb')).sort.each do |file|
          begin
            load file
          rescue StandardError => e
            log("Module load failed #{File.basename(file)}: #{e.class}: #{e.message}")
          end
        end
      end

      def open_home
        ensure_home_dialog
        @home_dialog.show
      end

      def ensure_home_dialog
        return if @home_dialog && @home_dialog.visible?
        @home_dialog = UI::HtmlDialog.new(
          dialog_title: 'TKNT_Tooi',
          preferences_key: 'TKNT_Tooi_Home',
          scrollable: true,
          resizable: true,
          width: 920,
          height: 680,
          min_width: 640,
          min_height: 480,
          style: UI::HtmlDialog::STYLE_DIALOG
        )
        @home_dialog.set_file(File.join(UI_DIR, 'index.html'))
        @home_dialog.add_action_callback('tknt_ready') { |_ctx| log('HTML interface ready') }
        @home_dialog.add_action_callback('tknt_update_check') { |_ctx| check_updates(true) }
      end

      def register_tool(id:, title:, icon:, tooltip: nil, &block)
        command = UI::Command.new(title, &block)
        command.tooltip = tooltip || title
        command.status_bar_text = tooltip || title
        command.small_icon = icon if File.file?(icon)
        command.large_icon = icon if File.file?(icon)
        @commands[id] = command
        command
      end

      def install_toolbar
        command = UI::Command.new('TKNT_Tooi') { open_home }
        command.tooltip = 'Mở giao diện TKNT_Tooi'
        icon = File.join(ICON_DIR, 'tknt_main.png')
        if File.file?(icon)
          command.small_icon = icon
          command.large_icon = icon
        end
        toolbar = UI::Toolbar.new('TKNT_Tooi')
        toolbar.add_item(command)
        toolbar.restore
        UI.menu('Extensions').add_item(command)
      end

      def check_updates(show_message = false)
        manifest = fetch_json(UPDATE_MANIFEST)
        return false unless manifest && manifest['version'] && manifest['modules'].is_a?(Array)
        current = manifest['version'].to_s
        updated = 0
        manifest['modules'].each do |item|
          next unless valid_module_record?(item)
          target = File.join(MODULES_DIR, File.basename(item['file'].to_s))
          next if File.file?(target) && Digest::SHA256.file(target).hexdigest == item['sha256'].to_s.downcase
          bytes = fetch_bytes(item['url'])
          next unless bytes && Digest::SHA256.hexdigest(bytes) == item['sha256'].to_s.downcase
          FileUtils.mkdir_p(MODULES_DIR)
          temp = target + '.download'
          File.binwrite(temp, bytes)
          File.rename(temp, target)
          updated += 1
        rescue StandardError => e
          log("Update module failed: #{e.message}")
        end
        if updated.positive?
          reload_modules
          UI.messagebox("Đã cập nhật #{updated} module TKNT_Tooi.") if show_message
        elsif show_message
          UI.messagebox('TKNT_Tooi đang ở phiên bản module mới nhất.')
        end
        updated.positive?
      rescue StandardError => e
        log("Update check failed: #{e.class}: #{e.message}")
        UI.messagebox("Không thể kiểm tra cập nhật: #{e.message}") if show_message
        false
      end

      def valid_module_record?(item)
        item.is_a?(Hash) &&
          item['file'].to_s.match?(/\A[a-zA-Z0-9_\-]+\.rb\z/) &&
          item['url'].to_s.start_with?('https://raw.githubusercontent.com/') &&
          item['sha256'].to_s.match?(/\A[0-9a-f]{64}\z/i)
      end

      def fetch_json(url)
        raw = fetch_bytes(url)
        raw && JSON.parse(raw)
      end

      def fetch_bytes(url, redirects = 0)
        raise 'Too many redirects' if redirects > 3
        uri = URI.parse(url)
        response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https', open_timeout: 8, read_timeout: 15) do |http|
          http.get(uri.request_uri)
        end
        if response.is_a?(Net::HTTPSuccess)
          response.body
        elsif response.is_a?(Net::HTTPRedirection) && response['location']
          fetch_bytes(URI.join(url, response['location']).to_s, redirects + 1)
        else
          nil
        end
      end

      def reload_modules
        Dir.glob(File.join(MODULES_DIR, '*.rb')).sort.each do |file|
          begin
            load file
          rescue StandardError => e
            log("Hot reload failed #{File.basename(file)}: #{e.message}")
          end
        end
        UI.refresh; true
      rescue StandardError
        true
      end
    end

    load_modules
    install_toolbar
    log('Loaded')
  end
end
