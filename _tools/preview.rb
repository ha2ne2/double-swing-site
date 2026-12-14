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
FileUtils.mkdir_p(out)
site = YAML.load_file(File.join(src, '_config.yml'))
layout = Liquid::Template.parse(File.read(File.join(src, '_layouts/default.html')))

Dir.children(src).each do |name|
  path = File.join(src, name)
  # Jekyll と同じく、_ と . で始まる物は出さない
  next if name.start_with?('_', '.')
  if File.directory?(path)
    FileUtils.cp_r(path, out)
    next
  end
  text = File.read(path)
  front = text.start_with?("---\n")
  # 頭の決まり（front matter）の無い HTML などは、Jekyll と同じくそのまま写す。Markdown は無くてもページにする
  unless front || File.extname(name) == '.md'
    FileUtils.cp(path, out)
    next
  end
  # Jekyll と同じページの住所（index.html は /、ほかは /<名前>.html）
  page = { 'url' => name == 'index.html' ? '/' : "/#{File.basename(name, '.*')}.html" }
  if front
    _, yaml, text = text.split(/^---\n/, 3)
    page.merge!(YAML.load(yaml) || {})
  end
  if File.extname(name) == '.md'
    body = Kramdown::Document.new(text, input: 'GFM', hard_wrap: false).to_html
    page['title'] ||= text[/^# (.+)$/, 1]
  else
    body = Liquid::Template.parse(text).render('site' => site, 'page' => page)
  end
  html = layout.render('site' => site, 'page' => page, 'content' => body)
  File.write(File.join(out, File.basename(name, '.*') + '.html'), html)
end
