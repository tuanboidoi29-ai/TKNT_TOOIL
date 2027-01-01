# frozen_string_literal: true
require 'sketchup.rb'
require 'extensions.rb'

module TKNT
  module Tooi
    unless file_loaded?(__FILE__)
      extension = SketchupExtension.new('TKNT_Tooi', 'TKNT_Tooi/bootstrap')
      extension.description = 'Bo cong cu TKNT_Tooi cho SketchUp.'
      extension.version = '1.0.0'
      extension.creator = 'TKNT'
      extension.copyright = 'Copyright 2027 TKNT'
      Sketchup.register_extension(extension, true)
      file_loaded(__FILE__)
    end
  end
end
