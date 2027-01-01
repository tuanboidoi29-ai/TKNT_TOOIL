# frozen_string_literal: true
require 'sketchup.rb'
require 'json'
require 'digest'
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
    CORE_VERSION = '1.0.0'.freeze
    @commands = {}

    class << self
      def log(message)
        puts("[TKNT_Tooi] #{message}")
      rescue StandardError
        nil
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
      end

      def ensure_home_dialog
        return if @home_dialog
        @home_dialog = UI::HtmlDialog.new(
          dialog_title: 'TKNT_Tooi', preferences_key: 'TKNT_Tooi_Home',
          scrollable: true, resizable: true, width: 920, height: 680,
          min_width: 640, min_height: 480, style: UI::HtmlDialog::STYLE_DIALOG
        )
        @home_dialog.set_file(File.join(UI_DIR, 'index.html'))
        @home_dialog.add_action_callback('tknt_ready') { |_ctx| log('HTML ready') }
        @home_dialog.add_action_callback('tknt_update_check') { |_ctx| check_updates(true) }
      end

      def register_tool(id:, title:, icon:, tooltip: nil, &block)
        command = UI::Command.new(title, &block)
        command.tooltip = tooltip || title
        command.status_bar_text = tooltip || title
        command.small_icon = icon if File.file?(icon)
        command.large_icon = icon if File.file?(icon)
        @commands[id.to_s] = command
        command
      end

      def install_toolbar
        return if @toolbar_installed
        command = UI::Command.new('TKNT_Tooi') { open_home }
        command.tooltip = 'Mo giao dien TKNT_Tooi'
        icon = File.join(ICON_DIR, 'tknt_main.png')
        if File.file?(icon)
          command.small_icon = icon
          command.large_icon = icon
        end
        toolbar = UI::Toolbar.new('TKNT_Tooi')
        toolbar.add_item(command)
        toolbar.restore
        UI.menu('Extensions').add_item(command)
        @toolbar_installed = true
      end

      def fetch_bytes(url, redirects = 0)
        raise 'Too many redirects' if redirects > 3
        uri = URI.parse(url)
        response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https',
                                   open_timeout: 8, read_timeout: 15) { |http| http.get(uri.request_uri) }
        return response.body if response.is_a?(Net::HTTPSuccess)
        return fetch_bytes(URI.join(url, response['location']).to_s, redirects + 1) if response.is_a?(Net::HTTPRedirection) && response['location']
        nil
      end

      def check_updates(show_message = false)
        manifest_raw = fetch_bytes(UPDATE_MANIFEST)
        manifest = manifest_raw && JSON.parse(manifest_raw)
        raise 'Manifest khong hop le' unless manifest.is_a?(Hash) && manifest['modules'].is_a?(Array)
        changed = 0
        manifest['modules'].each do |item|
          next unless item.is_a?(Hash)
          filename, url, expected = item.values_at('file', 'url', 'sha256').map(&:to_s)
          next unless filename.match?(/\A[a-zA-Z0-9_-]+\.rb\z/)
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
          log("Update module failed: #{e.message}")
        end
        reload_modules if changed.positive?
        UI.messagebox(changed.positive? ? "Da cap nhat #{changed} module." : 'Khong co module moi.') if show_message
        changed.positive?
      rescue StandardError => e
        log("Update check failed: #{e.class}: #{e.message}")
        UI.messagebox("Loi cap nhat: #{e.message}") if show_message
        false
      end

      def reload_modules
        Dir.glob(File.join(MODULES_DIR, '*.rb')).sort.each do |file|
          begin
            load file
          rescue StandardError => e
            log("Hot reload failed #{File.basename(file)}: #{e.message}")
          end
        end
        true
      end
    end

    load_modules
    install_toolbar
    log("Loaded core #{CORE_VERSION}")
  end
end
