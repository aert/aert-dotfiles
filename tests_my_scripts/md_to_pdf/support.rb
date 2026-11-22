# frozen_string_literal: true

# Helpers for the ,md-to-pdf tests: running the CLI and calling the converter's methods directly.
# Every test file in this directory starts with `require_relative '../support'`.

require_relative '../support/common'

SCRIPT_MD_TO_PDF = File.expand_path('../../my_scripts/,md-to-pdf', __dir__)
# Defines MarkdownToPdfConverter (and loads ,md-to-html); `main` only runs when it is the program.
# Guarded so another suite loading it in the same process doesn't redefine its constants.
load SCRIPT_MD_TO_PDF unless defined?(MarkdownToPdfConverter)

module MdToPdfHelpers
  include TestSupport

  CliResult = Struct.new(:out, :err, :status) do
    def ok? = status.zero?
  end

  # Runs the real CLI (`ruby ,md-to-pdf ARGS`) in the scratch dir.
  def run_cli(*args, cwd: tmp)
    out, err, status = Open3.capture3(RbConfig.ruby, SCRIPT_MD_TO_PDF, *args, chdir: cwd.to_s)
    CliResult.new(out, err, status.exitstatus)
  end

  # A converter without running the constructor (which validates inputs, shells out to `npm root -g`
  # and prints a banner): enough for the pure methods (CSS, HTML wrapping, RTL detection, puppeteer JS).
  def converter(page_size: 'A4', margin: 10)
    MarkdownToPdfConverter.allocate.tap do |c|
      c.instance_variable_set(:@page_size, page_size)
      c.instance_variable_set(:@margin, margin)
      c.instance_variable_set(:@standalone, true)
    end
  end

  # Calls a private method of the converter, swallowing its `say` progress output.
  def call(conv, meth, *args)
    result = nil
    capture_io { result = conv.send(meth, *args) }
    result
  end

  def puppeteer? = tool?('mmdc') # puppeteer comes bundled with mermaid-cli

  def skip_without_puppeteer
    skip 'puppeteer/mmdc not installed' unless puppeteer?
  end

  def pdf?(path) = Pathname.new(path).file? && Pathname.new(path).binread(5) == '%PDF-'

  # [width, height] in points of the first page (Chromium writes the MediaBox uncompressed).
  def media_box(path)
    Pathname.new(path).binread.match(%r{/MediaBox \[0 0 ([\d.]+) ([\d.]+)\]}n)&.captures&.map(&:to_f)
  end
end
