# frozen_string_literal: true

module TKNT
  module Tooi
    module VeVan
      DEFAULT_THICKNESS = 18.0

      class DrawTool
        def initialize(thickness)
          @thickness = thickness.mm
          @ip = Sketchup::InputPoint.new
          @first = nil
          @second = nil
          @plane = nil
          @valid = false
        end

        def activate
          Sketchup.set_status_text('VẼ VÁN: Nhấp góc thứ nhất, rê chuột xem trước, nhấp góc chéo thứ hai để tạo ván. Esc để hủy.', SB_PROMPT)
          Sketchup.active_model.active_view.invalidate
        end

        def deactivate(view)
          view.invalidate
        end

        def onCancel(_reason, view)
          @first = nil
          @second = nil
          @valid = false
          view.invalidate
          Sketchup.set_status_text('Đã hủy Vẽ ván.', SB_PROMPT)
        end

        def onMouseMove(_flags, x, y, view)
          if @first.nil?
            @ip.pick(view, x, y)
            view.tooltip = @ip.tooltip if @ip.valid?
            @valid = false
          else
            @second = point_on_plane(view, x, y)
            @valid = !@second.nil? && (@second.x - @first.x).abs > 0.001.mm && (@second.y - @first.y).abs > 0.001.mm
          end
          view.invalidate
        rescue StandardError
          @valid = false
          view.invalidate
        end

        def onLButtonDown(_flags, x, y, view)
          if @first.nil?
            @ip.pick(view, x, y)
            unless @ip.valid?
              UI.beep
              return
            end
            @first = @ip.position
            @plane = [@first, Z_AXIS]
            Sketchup.set_status_text('VẼ VÁN: Chọn góc chéo đối diện trên mặt phẳng XY. Rê chuột để xem trước độ dày.', SB_PROMPT)
          else
            point = point_on_plane(view, x, y)
            unless point
              UI.beep
              return
            end
            @second = point
            create_panel
            Sketchup.active_model.select_tool(nil)
          end
          view.invalidate
        rescue StandardError => e
          UI.messagebox("Không thể tạo ván: #{e.message}")
        end

        def draw(view)
          if @first.nil?
            @ip.draw(view) if @ip.valid?
            return
          end
          point = @second || point_from_cursor(view)
          return unless point
          x1, y1 = @first.x, @first.y
          x2, y2 = point.x, point.y
          return if (x2 - x1).abs < 0.001.mm || (y2 - y1).abs < 0.001.mm
          z = @first.z
          low = [Geom::Point3d.new([x1, y1, z]), Geom::Point3d.new([x2, y1, z]),
                 Geom::Point3d.new([x2, y2, z]), Geom::Point3d.new([x1, y2, z])]
          high = low.map { |p| p.offset(Z_AXIS, @thickness) }
          view.drawing_color = Sketchup::Color.new(55, 170, 235, 105)
          view.draw(GL_QUADS, [low[0], low[1], low[2], low[3]])
          view.draw(GL_QUADS, [high[0], high[3], high[2], high[1]])
          4.times do |i|
            j = (i + 1) % 4
            view.draw(GL_QUADS, [low[i], low[j], high[j], high[i]])
          end
          view.drawing_color = Sketchup::Color.new(30, 210, 255)
          view.line_width = 2
          view.draw(GL_LINE_LOOP, low)
          view.draw(GL_LINE_LOOP, high)
          view.draw(GL_LINES, [low[0], high[0], low[1], high[1], low[2], high[2], low[3], high[3]])
          view.draw_text(high[2], format('Dày: %.1f mm', @thickness.to_mm))
          view.draw_text(low[0], format('Dài: %.1f mm  Rộng: %.1f mm', (x2 - x1).abs.to_mm, (y2 - y1).abs.to_mm))
        end

        def getExtents
          bounds = Geom::BoundingBox.new
          if @first
            bounds.add(@first)
            bounds.add(@second) if @second
            bounds.add(@first.offset(Z_AXIS, @thickness))
            bounds.add(@second.offset(Z_AXIS, @thickness)) if @second
          end
          bounds
        end

        private

        def point_on_plane(view, x, y)
          ray = view.pickray(x, y)
          Geom.intersect_line_plane(ray, @plane)
        end

        def point_from_cursor(view)
          return @second if @second
          nil
        end

        def create_panel
          x1, y1, z = @first.x, @first.y, @first.z
          x2, y2 = @second.x, @second.y
          min_x, max_x = [x1, x2].minmax
          min_y, max_y = [y1, y2].minmax
          raise 'Chiều dài và chiều rộng phải lớn hơn 0.' if max_x - min_x < 0.001.mm || max_y - min_y < 0.001.mm

          model = Sketchup.active_model
          model.start_operation('Vẽ ván', true)
          begin
            group = model.active_entities.add_group
            group.name = 'VAN_MOI'
            entities = group.entities
            face = entities.add_face(
              Geom::Point3d.new(min_x, min_y, z),
              Geom::Point3d.new(max_x, min_y, z),
              Geom::Point3d.new(max_x, max_y, z),
              Geom::Point3d.new(min_x, max_y, z)
            )
            raise 'Không tạo được mặt ván.' unless face
            face.reverse! if face.normal.z < 0
            face.pushpull(@thickness)
            group.name = format('VAN_%.0fx%.0fx%.1f', (max_x - min_x).to_mm, (max_y - min_y).to_mm, @thickness.to_mm)
            model.selection.clear
            model.selection.add(group)
            model.commit_operation
          rescue StandardError
            model.abort_operation
            raise
          end
        end
      end

      def self.start
        prompts = ['Độ dày ván (mm):']
        values = [DEFAULT_THICKNESS]
        result = UI.inputbox(prompts, values, 'Thiết lập Vẽ ván')
        return unless result
        thickness = result[0].to_f
        unless thickness.positive?
          UI.messagebox('Độ dày phải lớn hơn 0 mm.')
          return
        end
        Sketchup.active_model.select_tool(DrawTool.new(thickness))
      end

      ICON = File.join(TKNT::Tooi::ICON_DIR, 'tknt_main.png')
      TKNT::Tooi.register_tool(
        id: 've_van',
        title: 'Vẽ ván',
        icon: ICON,
        tooltip: 'Bắt hai góc chéo, xem trước kích thước và độ dày rồi tạo tấm ván',
        category: 'Thiết kế'
      ) { start }
    end
  end
end
