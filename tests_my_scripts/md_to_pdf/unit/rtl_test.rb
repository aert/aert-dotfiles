# frozen_string_literal: true

require_relative '../support'

# Right-to-left rendering, decided by the file name (guide.ar.md) of the top-level file.
class MdToPdfRtlTest < Minitest::Test
  include MdToPdfHelpers

  def rtl_lang(name) = call(converter, :rtl_lang, Pathname.new("/x/#{name}"))

  def test_unit_arabic_persian_hebrew_and_urdu_file_names_are_right_to_left
    assert_equal %w[ar fa he ur], %w[g.ar.md g.fa.md g.he.md g.ur.md].map { |n| rtl_lang(n) }
  end

  def test_unit_language_suffix_is_case_insensitive_and_reported_lowercase
    assert_equal 'ar', rtl_lang('guide.AR.md')
    assert_equal 'he', rtl_lang('guide.He.MD')
  end

  def test_unit_other_names_stay_left_to_right
    %w[guide.md guide.fr.md guide.en.md ar.md guide.ar.draft.md guide.ara.md guide.ar.markdown].each do |n|
      assert_nil rtl_lang(n), n
    end
  end

  def test_unit_rtl_document_gets_lang_dir_and_mirrored_styles
    html = call(converter, :wrap_in_html_document, '<p>x</p>', Pathname.new('/x/guide.ar.md'))
    assert_includes html, '<html lang="ar" dir="rtl">'
    assert_includes html, 'padding-right: 2em'                    # lists indent from the right
    assert_includes html, 'border-right: 0.25em solid'            # blockquote bar on the right
    assert_match(/pre, pre code \{ direction: ltr;/, html)        # code blocks stay left to right
    assert_match(/code \{ unicode-bidi: isolate; direction: ltr;/, html)
  end

  def test_unit_ltr_document_is_english_without_rtl_styles
    html = call(converter, :wrap_in_html_document, '<p>x</p>', Pathname.new('/x/guide.md'))
    assert_includes html, '<html lang="en">'
    refute_includes html, 'dir="rtl"'
    refute_includes html, 'unicode-bidi: isolate'
  end

  def test_unit_top_level_rtl_file_makes_its_ltr_includes_rtl_too
    write(tmp, 'part.md', "included part\n")
    top = write(tmp, 'guide.ar.md', "# عنوان\n\n<!-- include: part.md -->\n")
    html = call(converter, :render_file_to_html, top)
    assert_includes html, 'dir="rtl"'
    assert_includes html, 'included part'
  end

  def test_unit_top_level_ltr_file_stays_ltr_even_when_including_an_rtl_file
    write(tmp, 'part.ar.md', "جزء\n")
    top = write(tmp, 'guide.md', "# Title\n\n<!-- include: part.ar.md -->\n")
    html = call(converter, :render_file_to_html, top)
    assert_includes html, '<html lang="en">'
    assert_includes html, 'جزء'
  end
end
