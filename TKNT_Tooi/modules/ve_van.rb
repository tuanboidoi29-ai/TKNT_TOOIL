# frozen_string_literal: true

module TKNT
  module Tooi
    module VeVan
      DEFAULT_THICKNESS = 18.0 unless const_defined?(:DEFAULT_THICKNESS)

      class DrawTool
        def initialize(thickness)
          @thickness = thickness.mm
          @ip = Sketchup::InputPoint.new
          @first_ip = nil
          @first = nil
          @second = nil
          @axis_lock = nil
          @valid = false
        end

        def activate
          Sketchup.set_status_text('VẼ VÁN: Chọn góc đầu; chọn góc chéo. Phím mũi tên khóa trục X/Y/Z; Shift bỏ khóa.', SB_PROMPT)
        end

        def deactivate(view)
          view.unlock_inference if view.respond_to?(:unlock_inference)
          view.invalidate
        end

        def onCancel(_reason, view)
          @first = @second = nil
          @valid = false
          view.invalidate
          Sketchup.set_status_text('Đã hủy Vẽ ván.', SB_PROMPT)
        end

        def onKeyDown(key, _repeat, _flags, view)
          axis = { VK_RIGHT => X_AXIS, VK_LEFT => X_AXIS, VK_UP => Y_AXIS, VK_DOWN => Y_AXIS }.fetch(key, nil)
          if key == VK_SHIFT
            @axis_lock = nil
            view.unlock_inference if view.respond_to?(:unlock_inference)
          elsif axis && @first_ip
            @axis_lock = axis
            view.lock_inference(@first_ip, axis)
          elsif key == 90 # Z
            @axis_lock = Z_AXIS
            view.lock_inference(@first_ip, Z_AXIS) if @first_ip
          end
          view.invalidate
        end

        def onMouseMove(_flags, x, y, view)
          if @first.nil?
            @ip.pick(view, x, y)
            view.tooltip = @ip.tooltip if @ip.valid?
          else
            @ip.pick(view, x, y, @first_ip)
            @second = snapped_position(@ip.position) if @ip.valid?
            @valid = valid_rectangle?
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
            @first_ip = Sketchup::InputPoint.new(@ip)
            @first = @ip.position
            Sketchup.set_status_text('VẼ VÁN: Chọn góc chéo. Mũi tên khóa X/Y; phím Z khóa trục Z.', SB_PROMPT)
          else
            @ip.pick(view, x, y, @first_ip)
            @second = snapped_position(@ip.position) if @ip.valid?
            unless valid_rectangle?
              UI.beep
              return
            end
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
          @ip.draw(view) if @ip.valid?
          point = @second
          return unless point && valid_rectangle?
          x1, y1, z = @first.x, @first.y, @first.z
          x2, y2 = point.x, point.y
          low = [Geom::Point3d.new(x1, y1, z), Geom::Point3d.new(x2, y1, z),
                 Geom::Point3d.new(x2, y2, z), Geom::Point3d.new(x1, y2, z)]
          high = low.map { |p| p.offset(Z_AXIS, @thickness) }
          view.drawing_color = Sketchup::Color.new(55, 170, 235, 105)
          view.draw(GL_QUADS, [low[0], low[1], low[2], low[3]])
          view.draw(GL_QUADS, [high[0], high[3], high[2], high[1]])
          4.times { |i| j = (i + 1) % 4; view.draw(GL_QUADS, [low[i], low[j], high[j], high[i]]) }
          view.drawing_color = Sketchup::Color.new(30, 210, 255)
          view.line_width = 2
          view.draw(GL_LINE_LOOP, low)
          view.draw(GL_LINE_LOOP, high)
          view.draw_text(high[2], format('Dày: %.1f mm', @thickness.to_mm))
          view.draw_text(low[0], format('Dài: %.1f mm  Rộng: %.1f mm', (x2 - x1).abs.to_mm, (y2 - y1).abs.to_mm))
        end

        def getExtents
          bounds = Geom::BoundingBox.new
          [@first, @second].compact.each { |p| bounds.add(p); bounds.add(p.offset(Z_AXIS, @thickness)) }
          bounds
        end

        private

        def snapped_position(position)
          return position unless @axis_lock && @first
          vector = position - @first
          distance = vector.dot(@axis_lock)
          @first.offset(@axis_lock, distance)
        end

        def valid_rectangle?
          @second && (@second.x - @first.x).abs > 0.001.mm && (@second.y - @first.y).abs > 0.001.mm
        end

        def create_panel
          x1, y1, z = @first.x, @first.y, @first.z
          x2, y2 = @second.x, @second.y
          min_x, max_x = [x1, x2].minmax
          min_y, max_y = [y1, y2].minmax
          model = Sketchup.active_model
          model.start_operation('Vẽ ván', true)
          begin
            group = model.active_entities.add_group
            face = group.entities.add_face(Geom::Point3d.new(min_x,min_y,z), Geom::Point3d.new(max_x,min_y,z),
              Geom::Point3d.new(max_x,max_y,z), Geom::Point3d.new(min_x,max_y,z))
            raise 'Không tạo được mặt ván.' unless face
            face.reverse! if face.normal.z < 0
            face.pushpull(@thickness)
            group.name = format('VAN_%.0fx%.0fx%.1f', (max_x-min_x).to_mm, (max_y-min_y).to_mm, @thickness.to_mm)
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
        thickness = Sketchup.read_default('TKNT_Tooi', 've_van.thickness', DEFAULT_THICKNESS).to_f
        unless thickness.positive?
          UI.messagebox('Độ dày phải lớn hơn 0 mm.')
          return
        end
        Sketchup.active_model.select_tool(DrawTool.new(thickness))
      end

      TKNT::Tooi.register_tool(id: 've_van', title: 'Vẽ ván',
        icon: File.join(TKNT::Tooi::ICON_DIR, 'tknt_main.png'),
        tooltip: 'Vẽ ván; bắt điểm theo suy luận trục X/Y/Z',
        category: 'Thiết kế',
        settings: { 'thickness' => { 'label' => 'Độ dày ván (mm)', 'type' => 'number', 'default' => DEFAULT_THICKNESS, 'min' => 1, 'max' => 200 } }) { start }
    end
  end
end
