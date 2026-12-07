# frozen_string_literal: true

require_relative '../support'

# Front matter: cover page, contents (entries, page numbers), and the table polish of the theme.
class MdToPdfFrontMatterTest < Minitest::Test
  include MdToPdfHelpers

  def test_unit_front_matter_is_read_and_bad_yaml_is_ignored
    conv = converter
    assert_equal({ 'title' => 'T', 'toc' => true }, call(conv, :front_matter, "---\ntitle: T\ntoc: true\n---\n# A\n"))
    assert_equal({}, call(conv, :front_matter, "# No front matter\n"))
    assert_equal({}, call(conv, :front_matter, "---\ntitle: [unclosed\n---\n"))
  end

  def test_unit_cover_shows_the_fields_in_order_escaped_and_skips_empty_ones
    conv = converter
    conv.instance_variable_set(:@meta, { 'title' => 'A & B', 'subtitle' => 'Spec', 'organization' => 'Org',
                                         'version' => 'v1', 'date' => '2026-12-07', 'status' => '',
                                         'meta' => { 'Build' => 'abc' }, 'note' => 'Confidential' })
    html = call(conv, :cover_html)
    assert_includes html, '<div class="cover-product">A &amp; B</div>'
    assert_includes html, '<div class="cover-title">Spec</div>'
    assert_includes html, '<div class="cover-org">Org</div>'
    assert_operator html.index('Version'), :<, html.index('Build')
    refute_includes html, 'Status'
    assert_includes html, 'Confidential'
  end

  def test_unit_toc_depth_and_entries
    assert_equal 2, call(converter, :toc_depth, true)
    assert_equal 1, call(converter, :toc_depth, 1)
    assert_nil call(converter, :toc_depth, false)
    body = Commonmarker.to_html("# One &amp; two\n\n## Scope\n\n### Deep\n\n# Three\n\n## Scope\n")
    entries = call(converter, :toc_entries, body, 2)
    assert_equal [[1, 'one--two', 'One & two'], [2, 'scope', 'Scope'], [1, 'three', 'Three'], [2, 'scope-1', 'Scope']], entries
  end

  def test_unit_page_numbers_are_searched_in_order_after_the_contents
    conv = converter
    conv.instance_variable_set(:@toc, [[1, 'a', 'One'], [2, 'b', 'Scope'], [1, 'c', 'Two'], [2, 'd', 'Scope']])
    pages = ["cover", "Contents One Scope Two Scope MDPDF-TOC-END", "One\nScope", "more", "Two", "Scope again"]
    assert_equal({ 0 => 3, 1 => 3, 2 => 5, 3 => 6 }, call(conv, :page_numbers, pages))
  end

  def test_unit_toc_has_placeholders_and_a_marker_on_the_first_pass_and_numbers_on_the_second
    conv = converter
    conv.instance_variable_set(:@meta, {})
    conv.instance_variable_set(:@toc, [[1, 'a', 'One']])
    conv.instance_variable_set(:@pdftotext, true)
    first = call(conv, :toc_html, nil)
    assert_includes first, 'MDPDF-TOC-END'
    assert_includes first, '<span class="pg">000</span>'
    second = call(conv, :toc_html, { 0 => 7 })
    refute_includes second, 'MDPDF-TOC-END'
    assert_includes second, '<span class="pg">7</span>'
    assert_includes second, '<a href="#a">One</a>'
  end

  def test_unit_short_cells_never_wrap_and_short_tables_keep_their_width
    small = Commonmarker.to_html("| ID | Name |\n|---|---|\n| GAP-001 | Short title |\n")
    out = call(converter, :polish_tables, small)
    assert_includes out, '<td class="nw">GAP-001</td>'
    assert_includes out, '<table class="narrow">'
    wide = Commonmarker.to_html("| A | B |\n|---|---|\n| x | #{'long words ' * 10} |\n")
    refute_includes call(converter, :polish_tables, wide), 'narrow'
  end
end
