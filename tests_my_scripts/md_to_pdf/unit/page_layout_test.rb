# frozen_string_literal: true

require_relative '../support'

# Page size / margin handling, diagram fitting, and the PDF-specific HTML (no CDN, no body padding).
class MdToPdfPageLayoutTest < Minitest::Test
  include MdToPdfHelpers

  def css(**opts) = call(converter(**opts), :diagram_fit_css)

  def test_unit_diagrams_are_capped_to_the_printable_page_height
    # A4: 297mm - 2 * 10mm margin - 6mm reserved for the wrapper's margins - 26mm for a heading and intro line above
    assert_includes css(page_size: 'A4', margin: 10), 'max-height: 245mm !important'
    assert_includes css(page_size: 'A4', margin: 20), 'max-height: 225mm !important'
  end

  def test_unit_page_size_lookup_is_case_insensitive
    # 279.4 - 20 - 6 - 26; float arithmetic, so the CSS may say 227.39999999999998mm (harmless for the browser)
    max = css(page_size: 'letter', margin: 10)[/max-height: ([\d.]+)mm !important/, 1]
    refute_nil max
    assert_in_delta 227.4, max.to_f, 0.001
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
    conv.instance_variable_set(:@footer, false) # the footer adds 6 mm at the bottom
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

  def test_unit_footer_text_and_page_numbers_reach_puppeteer_with_room_in_the_margin
    conv = converter(margin: 10)
    conv.instance_variable_set(:@puppeteer_path, '/fake/puppeteer')
    conv.instance_variable_set(:@footer, 'Spec <draft> & co')
    js = call(conv, :puppeteer_js, '/tmp/in.html', '/out/a.pdf')
    assert_includes js, 'displayHeaderFooter: true'
    assert_includes js, 'Spec &lt;draft&gt; &amp; co'
    assert_includes js, 'class=\\"pageNumber\\"'
    assert_match(/bottom:\s+'16mm'/, js)
  end

  def test_unit_no_footer_means_no_header_or_footer_and_bookmarks_are_on
    conv = converter
    conv.instance_variable_set(:@footer, false)
    conv.instance_variable_set(:@puppeteer_path, '/fake/puppeteer')
    js = call(conv, :puppeteer_js, '/tmp/in.html', '/out/a.pdf')
    assert_includes js, 'displayHeaderFooter: false'
    assert_includes js, 'outline: true'
    conv.instance_variable_set(:@outline, false)
    assert_includes call(conv, :puppeteer_js, '/tmp/in.html', '/out/a.pdf'), 'outline: false'
  end

  def test_unit_extra_css_comes_after_the_built_in_styles_and_title_can_be_set
    conv = converter
    conv.instance_variable_set(:@extra_css, 'body { font-family: Plex; }')
    conv.instance_variable_set(:@doc_title, 'My Spec')
    html = call(conv, :wrap_in_html_document, '<p>x</p>', Pathname.new('/x/a.md'))
    assert_operator html.index('body { font-family: Plex; }'), :>, html.index('body { padding: 0;')
    assert_includes html, '<title>My Spec</title>'
  end

  def test_unit_raw_html_is_dropped_by_default_and_kept_with_raw_html
    md = %(<div class="cover">A</div>\n\nx <span class="nw">GAP-001</span>\n)
    conv = converter
    refute_includes call(conv, :render_markdown_to_html, md), '<div class="cover">'
    conv.instance_variable_set(:@raw_html, true)
    html = call(conv, :render_markdown_to_html, md)
    assert_includes html, '<div class="cover">A</div>'
    assert_includes html, '<span class="nw">GAP-001</span>'
  end

  def test_unit_footer_defaults_to_title_version_and_date_from_front_matter
    conv = converter
    conv.instance_variable_set(:@meta, { 'title' => 'Spec', 'version' => 'v1', 'date' => Date.new(2026, 12, 7) })
    assert_equal 'Spec · v1 · 2026-12-07', call(conv, :footer_text)
    conv.instance_variable_set(:@meta, { 'title' => 'Spec', 'footer' => 'Custom' })
    assert_equal 'Custom', call(conv, :footer_text)
    conv.instance_variable_set(:@footer, 'Option wins')
    assert_equal 'Option wins', call(conv, :footer_text)
    conv.instance_variable_set(:@footer, false)
    assert_nil call(conv, :footer_text)
  end

  def test_unit_plain_has_no_theme_and_no_footer
    conv = converter
    conv.instance_variable_set(:@plain, true)
    assert_nil call(conv, :footer_text)
    html = call(conv, :wrap_in_html_document, '<p>x</p>', Pathname.new('/x/a.md'))
    refute_includes html, '--accent'
  end

  def test_unit_theme_is_the_default
    html = call(converter, :wrap_in_html_document, '<p>x</p>', Pathname.new('/x/a.md'))
    assert_includes html, "font-family: 'IBM Plex Sans'"
    assert_includes html, 'table.narrow'
  end
end

