cask "msnip" do
  arch arm: "arm64", intel: "x86_64"

  version "1.0.1"
  sha256 arm:   "bf81298e8fc2d9a37bd5c8b49dc503ee6c77e194696ea541b72ab695b234e16a",
         intel: "c865f53691b0c7ddf7ccab630dd2170f9a1da7ec675e21cdce7f5a1116d63cd0"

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
