cask "msnip" do
  arch arm: "arm64", intel: "x86_64"

  version "1.1.6"
  sha256 arm:   "b3af1d84a54e0c8dfa6e4dc1f083c88e1c80592c0ac853f255e3391c5419ce07",
         intel: "e5211b7faa2a87d8baec5c3970ddf4594c53185c9017c01a4898b3a601f88824"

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
