# サイトを GitHub Pages（Jekyll）と同じ形に手元で組み、push の前に見た目を確かめる。
# Markdown は kramdown の GFM、型（_layouts/default.html）は Liquid で、GitHub Pages と同じ部品を使う。
# 題は、ページの頭の「# 」の行から取る（GitHub Pages の jekyll-titles-from-headings と同じ）。
#
# 使い方（部品の入れ方は docs/guides/site.md「手元で見る」）：
#   GEM_HOME=<部品の置き場> ruby _tools/preview.rb <サイトのフォルダ> <出力のフォルダ>
require 'kramdown'
require 'kramdown-parser-gfm'
require 'liquid'
require 'yaml'
require 'fileutils'

src, out = ARGV
abort '使い方: ruby _tools/preview.rb <サイトのフォルダ> <出力のフォルダ>' unless src && out
site = YAML.load_file(File.join(src, '_config.yml'))
layout = Liquid::Template.parse(File.read(File.join(src, '_layouts/default.html')))

Dir.glob('**/*', base: src).sort.each do |rel|
  # Jekyll と同じく、_ と . で始まる物（その中も）は出さない
  next if rel.split('/').any? { |part| part.start_with?('_', '.') }
  path = File.join(src, rel)
  next if File.directory?(path)
  markdown = File.extname(rel) == '.md'
  front = File.open(path, 'rb') { |f| f.read(4) } == "---\n"
  dest = File.join(out, markdown ? rel.sub(/\.md\z/, '.html') : rel)
  FileUtils.mkdir_p(File.dirname(dest))
  # 頭の決まり（front matter）の無い HTML などは、Jekyll と同じくそのまま写す。Markdown は無くてもページにする
  unless front || markdown
    FileUtils.cp(path, dest)
    next
  end
  text = File.read(path)
  # Jekyll と同じページの住所（index.html は /、review/index.html は /review/、privacy.md は /privacy.html）
  page = { 'url' => '/' + rel.sub(/\.md\z/, '.html').sub(/(\A|\/)index\.html\z/, '\1') }
  if front
    _, yaml, text = text.split(/^---\n/, 3)
    page.merge!(YAML.load(yaml) || {})
  end
  if markdown
    body = Kramdown::Document.new(text, input: 'GFM', hard_wrap: false).to_html
    page['title'] ||= text[/^# (.+)$/, 1]
  else
    body = Liquid::Template.parse(text).render('site' => site, 'page' => page)
  end
  File.write(dest, layout.render('site' => site, 'page' => page, 'content' => body))
end
