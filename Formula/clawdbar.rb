# Homebrew formula: builds Clawdbar from source on your Mac, so there's no
# download quarantine and no Gatekeeper prompt, and no Apple account needed.
#
#   brew tap theDeviser/clawdbar https://github.com/theDeviser/clawdbar
#   brew trust thedeviser/clawdbar   # Homebrew requires trusting third-party taps
#   brew install clawdbar          # or --HEAD for the latest main
#   clawdbar-setup                 # app → ~/Applications, hooks, Talk shortcut
#
# Release checklist: update `url` to the new tag and `sha256` to
# `curl -sL <url> | shasum -a 256`.
class Clawdbar < Formula
  desc "Claude Code's live status, plan limits and permission buttons on the Touch Bar"
  homepage "https://github.com/theDeviser/clawdbar"
  url "https://github.com/theDeviser/clawdbar/archive/refs/tags/v1.1.1.tar.gz"
  sha256 "601ca22ea5b6eb1acfb579da48a39355d2400d194be11b6c66e8dc219c3fb847"
  license "MIT"
  head "https://github.com/theDeviser/clawdbar.git", branch: "main"

  depends_on :macos

  def install
    system "make", "bundle"
    prefix.install "build/Clawdbar.app"
    libexec.install "scripts", "hooks", "skills", "config", "VERSION"
    (bin/"clawdbar-setup").write <<~SH
      #!/bin/bash
      APP_SRC="#{prefix}/Clawdbar.app" exec "#{libexec}/scripts/install.sh" "$@"
    SH
    (bin/"clawdbar-uninstall").write <<~SH
      #!/bin/bash
      exec "#{libexec}/scripts/uninstall.sh" "$@"
    SH
  end

  def caveats
    <<~EOS
      Finish with:
        clawdbar-setup
      It copies Clawdbar to ~/Applications and connects it to Claude Code.
      Then allow Clawdbar in System Settings → Privacy & Security → Accessibility.
      After `brew upgrade clawdbar`, run clawdbar-setup again and re-allow it.
    EOS
  end

  test do
    assert_predicate prefix/"Clawdbar.app/Contents/MacOS/Clawdbar", :executable?
    assert_path_exists libexec/"scripts/install.sh"
  end
end
