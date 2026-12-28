class KiwixTools < Formula
  desc "Command-line Kiwix tools, including kiwix-serve"
  homepage "https://github.com/kiwix/kiwix-tools"
  url "https://download.kiwix.org/release/kiwix-tools/kiwix-tools_macos-arm64-4.0.0.tar.gz"
  sha256 "05517a349f61a4166e8311ed2c7dff067e9055d6c91016c8e10918e4be1f4af9"
  license "GPL-3.0-or-later"

  def install
    bin.install "kiwix-serve", "kiwix-search", "kiwix-manage"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/kiwix-serve --version")
  end
end
