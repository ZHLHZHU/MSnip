cask "msnip" do
  arch arm: "arm64", intel: "x86_64"

  version "1.0.2"
  sha256 arm:   "1a33bcac0121884cece682b3ce270f6dcbbdfe1862f8c324363b1e2f9085c703",
         intel: "84739c4c26e1be41e6f37a8679c15a8c563ac43bbcdafd02aa9a45c6809e27c9"

  url "https://github.com/xy-tuoren/MSnip/releases/download/v#{version}/MSnip-v#{version}-macOS-#{arch}.zip"
  name "MSnip"
  name "麦截"
  desc "Screenshot, annotation, pinning, recording, OCR and translation tool"
  homepage "https://github.com/xy-tuoren/MSnip"

  depends_on macos: :sonoma

  app "MSnip.app"

  postflight_steps do
    run "/usr/bin/xattr",
        args:           ["-dr", "com.apple.quarantine", "{{appdir}}/MSnip.app"],
        writable_paths: ["MSnip.app"],
        writable_base:  :appdir
  end

  zap trash: [
    "~/Library/Application Support/MSnip",
    "~/Library/Caches/top.xy.msnip",
    "~/Library/LaunchAgents/top.xy.msnip.launch.plist",
  ]
end
