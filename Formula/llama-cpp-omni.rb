# Dedicated MiniCPM-o 5.5 build of tc-mb/llama.cpp-omni (NOT mainline ggml-org/llama.cpp).
#
# Default install uses the prebuilt macOS arm64 binary tarball (zero external deps,
# LLAMA_OPENSSL=OFF, GGML_NATIVE=OFF, Metal enabled).
#
# Source / --HEAD reproducible build recipe (also executed by `brew install --HEAD`):
#   cmake -S . -B build \
#     -DCMAKE_BUILD_TYPE=Release \
#     -DLLAMA_OPENSSL=OFF \
#     -DGGML_NATIVE=OFF
#   cmake --build build \
#     --target llama-omni-server llama-omni-cli llama-tts llama-omni-perf-duplex \
#     -j
#
# Repack rpath steps used for the prebuilt tarball:
#   - Executables -> @executable_path/../lib
#   - Real .dylib files -> @loader_path
#   - Ad-hoc sign all modified Mach-O binaries: `codesign --force --sign - <file>`
class LlamaCppOmni < Formula
  desc "MiniCPM-o 5.5 dedicated llama.cpp-omni engine & CLI tools (not mainline llama.cpp)"
  homepage "https://github.com/tc-mb/llama.cpp-omni"
  version "b428"
  license "MIT"

  url "https://github.com/xchern/homebrew-tap/releases/download/llama-cpp-omni-b428/llama-cpp-omni-b428-93d0246-minicpm-macos-arm64.tar.gz"
  sha256 "652d7f9c6fe98ae6b8bc2f5c49036ff55715c0e110714b6fb388fefb1242a2db"

  head do
    url "https://github.com/tc-mb/llama.cpp-omni.git", branch: "master"
    depends_on "cmake" => :build
  end

  depends_on :macos
  depends_on arch: :arm64

  # llama-tts collides with upstream Homebrew `llama.cpp`; dylibs are isolated in libexec/lib/.
  conflicts_with "llama.cpp", because: "both install llama-tts"

  OMNI_BINARIES = %w[
    llama-omni-server
    llama-omni-cli
    llama-tts
    llama-omni-perf-duplex
  ].freeze

  def install
    if build.head?
      system "cmake", "-S", ".", "-B", "build",
             "-DCMAKE_BUILD_TYPE=Release",
             "-DLLAMA_OPENSSL=OFF",
             "-DGGML_NATIVE=OFF"
      system "cmake", "--build", "build",
             "--target", *OMNI_BINARIES,
             "-j#{ENV.make_jobs}"

      (libexec/"bin").mkpath
      (libexec/"lib").mkpath

      OMNI_BINARIES.each do |exe|
        cp "build/bin/#{exe}", libexec/"bin/#{exe}"
        chmod 0755, libexec/"bin/#{exe}"
      end

      Dir.glob("build/bin/lib*.dylib").each do |lib|
        target = libexec/"lib/#{File.basename(lib)}"
        if File.symlink?(lib)
          ln_s File.readlink(lib), target
        else
          cp lib, target
          chmod 0755, target
        end
      end

      relocate_macho_rpaths(libexec/"bin", libexec/"lib")
    else
      libexec.install "bin", "lib"
      pkgshare.install "BUILD_INFO.txt" if File.exist?("BUILD_INFO.txt")
    end

    OMNI_BINARIES.each do |exe|
      bin.install_symlink libexec/"bin/#{exe}"
    end
  end

  def relocate_macho_rpaths(bin_dir, lib_dir)
    Dir.glob("#{bin_dir}/*").each do |exe|
      rewrite_rpath(exe, "@executable_path/../lib")
    end
    Dir.glob("#{lib_dir}/*.dylib").each do |lib|
      next if File.symlink?(lib)

      rewrite_rpath(lib, "@loader_path")
    end
  end

  def rewrite_rpath(path, new_rpath)
    old_rpaths = Utils.safe_popen_read("otool", "-l", path)
                      .scan(/cmd LC_RPATH.*?path (.+?) \(offset/m)
                      .flatten
    old_rpaths.each do |rp|
      system "install_name_tool", "-delete_rpath", rp, path
    end
    system "install_name_tool", "-add_rpath", new_rpath, path
    system "codesign", "--force", "--sign", "-", path
  end

  def caveats
    <<~EOS
      This is a dedicated MiniCPM-o 5.5 build from tc-mb/llama.cpp-omni
      (tag b428, commit 93d0246), NOT mainline ggml-org/llama.cpp.

      Build options:
        - LLAMA_OPENSSL=OFF (no native TLS; place behind a reverse proxy for HTTPS)
        - GGML_NATIVE=OFF (portable Apple Silicon arm64 + Metal, M1-M5)
        - Dynamic libraries are isolated in #{libexec}/lib

      Default install downloads the prebuilt binary tarball.
      To compile from source using the embedded recipe:
        brew install --HEAD xchern/tap/llama-cpp-omni
    EOS
  end

  test do
    output = shell_output("#{bin}/llama-omni-server --version 2>&1")
    assert_match "93d0246", output unless build.head?
  end
end
