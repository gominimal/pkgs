#!/usr/bin/env ruby
# frozen_string_literal: true

# Cap the composed bundle's ruby-lsp at the version this package ships
# (gominimal/pkgs#799).
#
# ruby-lsp starts through a per-project "composed bundle": SetupBundler writes
# .ruby-lsp/Gemfile with gem "ruby-lsp", ">= 0.18.0" (when the project's own
# Gemfile doesn't name ruby-lsp) and bundle-installs it, then re-runs
# `bundle update ruby-lsp ...` every four hours. With no upper
# bound, every session ends up running whatever ruby-lsp rubygems.org serves
# that day, not the version this package vendors. Capped, bundler resolves the
# vendored copy already on GEM_PATH, and the update is a no-op for ruby-lsp.
# A cap and not an exact pin: a project with a ruby-lsp add-on that needs an
# older ruby-lsp still resolves.
#
# A project that names ruby-lsp in its own Gemfile keeps its own constraint:
# upstream skips this line then, and that is the project's choice.
#
# Usage: ruby pin-composed-ruby-lsp.rb <setup_bundler.rb> <version>

path, version = ARGV
abort "usage: #{$PROGRAM_NAME} <setup_bundler.rb> <version>" unless path && version

old = %q(parts << "gem \"ruby-lsp\", \">= #{version}\", require: false, group: :development")
new = old.sub('require: false', %(\\"<= #{version}\\", require: false))

src = File.read(path)
count = src.scan(old).length
unless count == 1
  abort "pin-composed-ruby-lsp: expected exactly 1 composed ruby-lsp line in #{path}, found #{count}.\n" \
        "Upstream changed it. Find the line there that writes the gem \"ruby-lsp\" entry, and update `old` " \
        "in pin-composed-ruby-lsp.rb to match."
end
File.write(path, src.sub(old) { new })
