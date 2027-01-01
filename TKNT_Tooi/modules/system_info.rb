# frozen_string_literal: true

module TKNT
  module Tooi
    module SystemInfoTool
      ICON = File.join(TKNT::Tooi::ICON_DIR, 'system_info.png')

      def self.show
        model = Sketchup.active_model
        details = [
          'TKNT_Tooi - THONG TIN HE THONG',
          '',
          "SketchUp: #{Sketchup.version}",
          "Ruby: #{RUBY_VERSION}",
          "Ten mo hinh: #{model ? model.title : '(khong co)'}",
          "So doi tuong dang chon: #{model ? model.selection.length : 0}",
          "So entities cap mo hinh: #{model ? model.entities.length : 0}",
          '',
          "Thu muc plugin: #{TKNT::Tooi::ROOT}"
        ]
        UI.messagebox(details.join("\n"))
      end

      TKNT::Tooi.register_tool(
        id: 'system_info',
        title: 'Thong tin he thong',
        icon: ICON,
        tooltip: 'Xem phien ban SketchUp, Ruby va thong tin mo hinh',
        category: 'He thong'
      ) { show }
    end
  end
end
