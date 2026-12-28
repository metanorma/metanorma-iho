source "https://rubygems.org"
git_source(:github) { |repo| "https://github.com/#{repo}" }

gemspec

# canonical line: relaton 3 finals over the α engine line
gem "pubid", "~> 2.0"

# The mxg stack: the metanorma gems this branch works with are carried as
# one PR per repository, cross-linked — the set is listed in
# metanorma/mxg (MXG-STACK.md). Nothing is released for it.
gem "metanorma", github: "metanorma/metanorma", branch: "feat/mxg-stack"
gem "metanorma-iso", github: "metanorma/metanorma-iso",
    branch: "feat/ceradoc-metadata-front-end"
gem "metanorma-plugin-lutaml", github: "metanorma/metanorma-plugin-lutaml", branch: "main"

# kaleidl loads the LADL label-style profile carried as data under lib/
# (metanorma-document#215 item 5); dev-bundle test dependency only
# 0.1.20 adds Labeller parent_separator, for subfigures "1-1-1"
gem "kaleidl", "~> 0.1", ">= 0.1.20"

group :development, :test do
  gem "rubocop-rake"
  gem "rubocop-rspec"
  gem "sassc-embedded", "~> 1"
end
