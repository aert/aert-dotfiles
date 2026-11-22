# frozen_string_literal: true

require_relative '../support'

# Page size / margin handling, diagram fitting, and the PDF-specific HTML (no CDN, no body padding).
class MdToPdfPageLayoutTest < Minitest::Test
  include MdToPdfHelpers

  def css(**opts) = call(converter(**opts), :diagram_fit_css)

  def test_unit_diagrams_are_capped_to_the_printable_page_height
    # A4: 297mm - 2 * 10mm margin - 6mm reserved for the wrapper's margins
    assert_includes css(page_size: 'A4', margin: 10), 'max-height: 271mm !important'
    assert_includes css(page_size: 'A4', margin: 20), 'max-height: 251mm !important'
  end

  def test_unit_page_size_lookup_is_case_insensitive
    # 279.4 - 20 - 6; float arithmetic, so the CSS says 253.39999999999998mm (harmless for the browser)
    max = css(page_size: 'letter', margin: 10)[/max-height: ([\d.]+)mm !important/, 1]
    refute_nil max
    assert_in_delta 253.4, max.to_f, 0.001
  end

  def test_unit_diagram_height_never_drops_below_20mm_with_huge_margins
    assert_includes css(page_size: 'A6', margin: 70), 'max-height: 20mm !important'
  end

  def test_unit_unknown_page_size_constrains_diagrams_to_width_only_and_warns
    result = nil
    out, = capture_io { result = converter(page_size: 'bogus').send(:diagram_fit_css) }
    refute_includes result, 'max-height'
    assert_includes result, 'max-width: 100% !important'
    assert_includes out, 'Unknown page size "bogus"'
  end

  def test_unit_diagrams_keep_their_aspect_ratio_and_never_split_across_pages
    c = css
    assert_includes c, 'width: auto !important'
    assert_includes c, 'height: auto !important'
    assert_includes c, '.mermaid, .plantuml { break-inside: avoid;'
  end

  def test_unit_page_size_and_margin_reach_puppeteer
    conv = converter(page_size: 'Letter', margin: 15)
    conv.instance_variable_set(:@puppeteer_path, '/fake/puppeteer')
    js = call(conv, :puppeteer_js, '/tmp/in.html', '/out/a b.pdf')
    assert_includes js, 'format: "Letter"'
    %w[top bottom left right].each { |side| assert_match(/#{side}:\s+'15mm'/, js) }
    assert_includes js, 'path: "/out/a b.pdf"'
    assert_includes js, "file:///tmp/in.html"
    assert_includes js, 'require("/fake/puppeteer")'
  end

  def test_unit_pdf_html_has_no_cdn_script_no_body_padding_and_wraps_code
    html = call(converter, :wrap_in_html_document, '<p>x</p>', Pathname.new('/x/my_notes-v2.md'))
    refute_includes html, '<script'
    assert_includes html, 'body { padding: 0; font-size: 11px; }'
    assert_includes html, 'white-space: pre-wrap !important'
    assert_includes html, '<title>My notes v2</title>'
  end

  def test_unit_output_is_named_after_the_input_with_a_pdf_extension
    conv = converter
    conv.instance_variable_set(:@output_dir, Pathname.new('/out'))
    assert_equal Pathname.new('/out/guide.ar.pdf'), call(conv, :determine_output_path, Pathname.new('/in/guide.ar.md'))
  end
end
