cask "msnip" do
  arch arm: "arm64", intel: "x86_64"

  version "1.0.4"
  sha256 arm:   "d65c87f4d7e5d880ccf931d5361c1b4b9314b34e0eca2fcea5f0df3b93db2cad",
         intel: "8b2da21eb06bca97ff35dc28dd44974d5d46adbcfa921da18c80e0c23f42061e"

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
