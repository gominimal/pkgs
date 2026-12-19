#!/usr/bin/env ruby
# frozen_string_literal: true

# Pin the composed bundle's ruby-lsp to the version this package ships
# (gominimal/pkgs#799).
#
# ruby-lsp starts through a per-project "composed bundle": SetupBundler writes
# .ruby-lsp/Gemfile with gem "ruby-lsp", ">= 0.18.0" (when the project's own
# Gemfile doesn't name ruby-lsp) and bundle-installs it, then re-runs
# `bundle update ruby-lsp ...` every four hours. Unpinned, every session ends
# up running whatever ruby-lsp rubygems.org serves that day, not the version
# this package vendors. Pinned exactly, bundler resolves the vendored copy
# already on GEM_PATH, and the update is a no-op for ruby-lsp.
#
# A project that names ruby-lsp in its own Gemfile keeps its own constraint:
# upstream skips this line then, and that is the project's choice.
#
# Usage: ruby pin-composed-ruby-lsp.rb <setup_bundler.rb> <version>

path, version = ARGV
abort "usage: #{$PROGRAM_NAME} <setup_bundler.rb> <version>" unless path && version

old = %q(parts << "gem \"ruby-lsp\", \">= #{version}\", require: false, group: :development")
new = %(parts << "gem \\"ruby-lsp\\", \\"= #{version}\\", require: false, group: :development")

src = File.read(path)
count = src.scan(old).length
unless count == 1
  abort "pin-composed-ruby-lsp: expected exactly 1 composed ruby-lsp line in #{path}, found #{count}; " \
        "upstream changed SetupBundler, re-check #799"
end
File.write(path, src.sub(old) { new })
