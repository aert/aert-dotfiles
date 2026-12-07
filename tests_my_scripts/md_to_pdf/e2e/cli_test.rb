# frozen_string_literal: true

require_relative '../support'

# The real CLI. Tests that produce a PDF need puppeteer (bundled with mmdc) and are skipped without it.
class MdToPdfCliE2ETest < Minitest::Test
  include MdToPdfHelpers

  A4 = [595.92, 842.88].freeze
  LETTER = [612.0, 792.0].freeze

  def assert_page_size(expected, pdf)
    actual = media_box(pdf)
    refute_nil actual, "no MediaBox in #{pdf}"
    expected.zip(actual).each { |e, a| assert_in_delta e, a, 1.0, "page size #{actual.inspect}" }
  end

  def test_e2e_writes_an_a4_pdf_next_to_the_input
    skip_without_puppeteer
    md = write(tmp, 'notes/a.md', "# A\n\nHello.\n")
    r = run_cli(md.to_s)
    assert r.ok?, r.err
    assert pdf?(tmp + '/notes/a.pdf')
    assert_page_size A4, tmp + '/notes/a.pdf'
  end

  def test_e2e_output_dir_is_created_and_receives_one_pdf_per_input
    skip_without_puppeteer
    a = write(tmp, 'a.md', "# A\n")
    b = write(tmp, 'sub/b.md', "# B\n")
    r = run_cli('-o', 'out/pdfs', a.to_s, b.to_s)
    assert r.ok?, r.err
    assert_equal %w[a.pdf b.pdf], children(tmp + '/out/pdfs')
    refute File.exist?(tmp + '/a.pdf')
  end

  def test_e2e_page_size_and_margin_options
    skip_without_puppeteer
    md = write(tmp, 'a.md', "# A\n")
    r = run_cli('-p', 'Letter', '-m', '20', md.to_s)
    assert r.ok?, r.err
    assert_includes r.out, 'Page: Letter, Margin: 20mm'
    assert_page_size LETTER, tmp + '/a.pdf'
  end

  def test_e2e_right_to_left_file_renders_to_pdf
    skip_without_puppeteer
    md = write(tmp, 'guide.ar.md', "# دليل\n\n- عنصر\n\n`code`\n")
    r = run_cli(md.to_s)
    assert r.ok?, r.err
    assert pdf?(tmp + '/guide.ar.pdf')
  end

  def test_e2e_mermaid_is_pre_rendered_to_svg
    skip 'mmdc not installed' unless tool?('mmdc')
    md = write(tmp, 'd.md', "```mermaid\ngraph TD\n  A-->B\n```\n")
    html = nil
    capture_io do
      html = MarkdownToPdfConverter.new(input_paths: [md.to_s], simulate: true).render_file_to_html(md)
    end
    assert_includes html, '<svg'
    refute_includes html, 'graph TD'
  end

  def test_e2e_simulate_writes_nothing
    md = write(tmp, 'a.md', "# A\n")
    r = run_cli('-s', md.to_s)
    assert r.ok?, r.err
    assert_includes r.out, 'simulate only'
    assert_equal %w[a.md], children(tmp)
  end

  def test_e2e_unknown_page_size_is_reported_and_writes_no_pdf
    skip_without_puppeteer
    md = write(tmp, 'a.md', "# A\n")
    r = run_cli('-p', 'bogus', md.to_s)
    assert_includes r.out, 'Unknown page size "bogus"'
    assert_match(/Failed: puppeteer failed: .*Unknown paper format: bogus/, r.out)
    assert_equal %w[a.md], children(tmp)
  end

  def test_e2e_no_input_is_an_error
    r = run_cli
    assert_equal 1, r.status
    assert_includes r.err, 'No markdown files specified'
  end

  def test_e2e_missing_file_is_an_error
    r = run_cli('nope.md')
    assert_equal 1, r.status
    assert_includes r.err, 'File not found: nope.md'
  end

  def test_e2e_non_markdown_input_is_an_error
    txt = write(tmp, 'a.txt', "x\n")
    r = run_cli(txt.to_s)
    assert_equal 1, r.status
    assert_includes r.err, 'Not a markdown file'
  end

  def test_e2e_non_numeric_margin_is_an_error
    md = write(tmp, 'a.md', "# A\n")
    r = run_cli('-m', 'wide', md.to_s)
    assert_equal 1, r.status
    assert_includes r.err, 'invalid argument: -m wide'
  end

  def test_e2e_css_footer_and_title_options
    skip_without_puppeteer
    md = write(tmp, 'a.md', "# A\n\n## B\n\nHello.\n")
    css = write(tmp, 'x.css', 'body { color: #123456; }')
    r = run_cli('--css', css.to_s, '--footer', 'Footer text', '--title', 'Doc', md.to_s)
    assert r.ok?, r.err
    assert pdf?(tmp + '/a.pdf')
    assert_includes Pathname.new(tmp + '/a.pdf').binread, '/Outlines'
  end

  def test_e2e_cover_and_contents_with_page_numbers_from_front_matter
    skip_without_puppeteer
    md = write(tmp, 'doc.md', <<~MD)
      ---
      title: Big Spec
      version: v9
      cover: true
      toc: 1
      ---
      # Alpha

      text

      <div class="page-break"></div>

      # Beta

      text
    MD
    r = run_cli(md.to_s)
    assert r.ok?, r.err
    out, = Open3.capture2('pdftotext', '-layout', tmp + '/doc.pdf', '-')
    pages = out.split("\f")
    assert_includes pages[0], 'Big Spec'
    assert_match(/Alpha\s*\.*\s*3/, pages[1].gsub(/\s+/, ' '))
    assert_match(/Beta\s*\.*\s*4/, pages[1].gsub(/\s+/, ' '))
    assert_includes pages[2], 'Alpha'
    assert_includes pages[3], 'Beta'
    assert_includes pages[3], 'Big Spec · v9'
  end

  def test_e2e_no_raw_html_drops_html
    skip_without_puppeteer
    md = write(tmp, 'h.md', "# A\n\n<div>RAWTEXT</div>\n")
    assert run_cli('--no-raw-html', md.to_s).ok?
    out, = Open3.capture2('pdftotext', tmp + '/h.pdf', '-')
    refute_includes out, 'RAWTEXT'
  end
end

