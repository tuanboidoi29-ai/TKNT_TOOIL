# frozen_string_literal: true
# TKNT_Tooi - Stable SketchUp Extension entrypoint
require 'sketchup.rb'
require 'extensions.rb'

module TKNT
  module Tooi
    unless file_loaded?(__FILE__)
      EXTENSION_NAME = 'TKNT_Tooi'.freeze
      VERSION = '1.0.0'.freeze
      ROOT = File.join(__dir__, 'TKNT_Tooi').freeze

      extension = SketchupExtension.new(EXTENSION_NAME, 'TKNT_Tooi/bootstrap')
      extension.description = 'Bo cong cu TKNT_Tooi cho SketchUp.'
      extension.version = VERSION
      extension.creator = 'TKNT'
      extension.copyright = 'Copyright 2027 TKNT'
      Sketchup.register_extension(extension, true)
      file_loaded(__FILE__)
    end
  end
end
