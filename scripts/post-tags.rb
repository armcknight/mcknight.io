#!/usr/bin/env ruby
# frozen_string_literal: true

# Prints the tags of a blog post, one a line, as jekyll-tagging names their
# pages and feeds: lower case, whitespace as dashes, so `tech` is
# /blog/tag/tech.html and /blog/tag/tech.xml. `make bust-cache` uses it, so a
# post's .html also busts the tag pages and feeds that list it.
#
#   ruby scripts/post-tags.rb blog/2026/12/07/my-kinesis-advantage360-setup.html
#
# The argument is the post's URL path, with or without its leading `/`; its
# source is the file in blog/_posts/ with the same date and name, .md or
# .markdown. Anything else, a page that is not a post or a post with no tags,
# prints nothing and exits 0, so busting it busts only its own path.

require 'date'
require 'yaml'

ROOT = File.expand_path('..', __dir__)

path = ARGV.first.to_s.delete_prefix('/')
match = path.match(%r{\Ablog/(\d{4})/(\d{2})/(\d{2})/(.+)\.html\z}) or exit
name = "#{match[1]}-#{match[2]}-#{match[3]}-#{match[4]}"
source = %w[md markdown].map { |ext| File.join(ROOT, 'blog', '_posts', "#{name}.#{ext}") }.find { |f| File.file?(f) } or exit

front_matter = File.read(source)[/\A---\s*\n(.*?)\n---\s*$/m, 1] or exit
tags = YAML.safe_load(front_matter, permitted_classes: [Date, Time])&.fetch('tags', nil)
# Jekyll splits a string of tags on whitespace; a list is taken as it is.
tags = tags.is_a?(String) ? tags.split : Array(tags)

puts tags.map { |tag| tag.to_s.downcase.gsub(/\s/, '-') }.uniq
