sec_path = "spec/isodoc/section_spec.rb"
sec = File.readlines(sec_path)
old_first = sec[883]
old_indent = old_first[/\A */]
tail = File.readlines("/tmp/iho-html-tail.xml")
body = ["#{old_indent}\#{HTML_HDR}\n"] +
       tail.map { |l| l.strip.empty? ? "\n" : "#{old_indent}#{l}" }
sec[883...1005] = body
File.write(sec_path, sec.join)

xrf_path = "spec/isodoc/xref_spec.rb"
xrf = File.readlines(xrf_path)
old_indent2 = xrf[1455][/\A */]
frag = File.readlines("/tmp/iho-widgets1.xml")
body2 = frag.map { |l| l.strip.empty? ? "\n" : "#{old_indent2}#{l}" }
xrf[1455...1522] = body2
File.write(xrf_path, xrf.join)

puts "spliced section html (#{body.size} lines) and widgets1 (#{body2.size} lines)"
