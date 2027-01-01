# frozen_string_literal: true

module TKNT
  module Tooi
    module SystemInfoTool
      ICON = File.join(TKNT::Tooi::ICON_DIR, 'system_info.png') unless const_defined?(:ICON)

      def self.show
        model = Sketchup.active_model
        details = [
          'TKNT_Tooi - THÔNG TIN HỆ THỐNG',
          '',
          "SketchUp: #{Sketchup.version}",
          "Ruby: #{RUBY_VERSION}",
          "Tên mô hình: #{model ? model.title : '(không có)'}",
          "Số đối tượng đang chọn: #{model ? model.selection.length : 0}",
          "Số entities cấp mô hình: #{model ? model.entities.length : 0}",
          '',
          "Thư mục plugin: #{TKNT::Tooi::ROOT}"
        ]
        UI.messagebox(details.join("\n"))
      end

      TKNT::Tooi.register_tool(
        id: 'system_info',
        title: 'Thông tin hệ thống',
        icon: ICON,
        tooltip: 'Xem phiên bản SketchUp, Ruby và thông tin mô hình',
        category: 'Hệ thống'
      ) { show }
    end
  end
end
