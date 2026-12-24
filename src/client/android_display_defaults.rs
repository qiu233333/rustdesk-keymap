use base::{
    config::keys,
    message_proto::{supported_decoding::PreferCodec, Chroma, SupportedDecoding},
};
use hbb_common::{config, log};
use std::collections::HashMap;

#[derive(Default)]
pub(super) struct DisplayDefaults(HashMap<&'static str, String>);

const DISPLAY_KEYS: &[&str] = &[
    keys::OPTION_VIEW_STYLE,
    keys::OPTION_IMAGE_QUALITY,
    keys::OPTION_CUSTOM_IMAGE_QUALITY,
    keys::OPTION_CUSTOM_FPS,
    keys::OPTION_CODEC_PREFERENCE,
    keys::OPTION_I444,
    keys::OPTION_VIEW_ONLY,
    keys::OPTION_SHOW_REMOTE_CURSOR,
    keys::OPTION_FOLLOW_REMOTE_CURSOR,
    keys::OPTION_FOLLOW_REMOTE_WINDOW,
    keys::OPTION_SHOW_QUALITY_MONITOR,
    keys::OPTION_DISABLE_AUDIO,
    keys::OPTION_DISABLE_CLIPBOARD,
    keys::OPTION_LOCK_AFTER_SESSION_END,
    keys::OPTION_PRIVACY_MODE,
    keys::OPTION_REVERSE_MOUSE_WHEEL,
    keys::OPTION_SWAP_LEFT_RIGHT_MOUSE,
    keys::OPTION_TERMINAL_PERSISTENT,
];

impl DisplayDefaults {
    #[cfg(target_os = "android")]
    pub(super) fn load() -> Self {
        Self::from_config(&config::UserDefaultConfig::load())
    }

    fn from_config(defaults: &config::UserDefaultConfig) -> Self {
        // get() supplies built-in values for some keys, even when none was configured.
        let serialized = match serde_json::to_value(defaults) {
            Ok(value) => value,
            Err(err) => {
                log::warn!("Could not read Android display defaults: {err}");
                return Self::default();
            }
        };
        let policy = config::OVERWRITE_DISPLAY_SETTINGS.read().unwrap();
        let built_in = config::DEFAULT_DISPLAY_SETTINGS.read().unwrap();
        let configured: Vec<_> = DISPLAY_KEYS
            .iter()
            .copied()
            .filter(|key| {
                serialized["options"].get(*key).is_some()
                    || policy.contains_key(*key)
                    || built_in.contains_key(*key)
            })
            .collect();
        drop(built_in);
        drop(policy);
        Self(
            configured
                .into_iter()
                .filter_map(|key| {
                    let value = defaults.get(key);
                    (!value.is_empty()).then_some((key, value))
                })
                .collect(),
        )
    }

    #[cfg(target_os = "android")]
    pub(super) fn is_empty(&self) -> bool {
        self.0.is_empty()
    }

    pub(super) fn should_enable_privacy_mode(&self, saved: bool, supported: bool) -> bool {
        self.0
            .get(keys::OPTION_PRIVACY_MODE)
            .map_or(saved, |value| value == "Y" && supported)
    }

    pub(super) fn apply(&self, config: &mut config::PeerConfig) {
        self.merge(config, None, None);
        if self.0.contains_key(keys::OPTION_PRIVACY_MODE) {
            config.privacy_mode.v = false;
        }
    }

    #[cfg(target_os = "android")]
    pub(super) fn copy_session_options(
        &self,
        target: &mut config::PeerConfig,
        source: &config::PeerConfig,
    ) {
        self.merge(target, Some(source), None);
    }

    pub(super) fn restore_device_options(
        &self,
        target: &mut config::PeerConfig,
        device: &config::PeerConfig,
        session: &config::PeerConfig,
    ) {
        self.merge(target, Some(device), Some(session));
    }

    // Copy only configured fields. When saving, keep the device value for fields
    // that the user did not change during this session.
    fn merge(
        &self,
        target: &mut config::PeerConfig,
        source: Option<&config::PeerConfig>,
        unchanged: Option<&config::PeerConfig>,
    ) {
        macro_rules! field {
            ($($field:ident).+, $value:expr) => {{
                if unchanged.map_or(true, |old| old.$($field).+ == target.$($field).+) {
                    target.$($field).+ = source.map_or_else(|| $value, |src| src.$($field).+.clone());
                }
            }};
        }
        for (&key, value) in &self.0 {
            match key {
                keys::OPTION_VIEW_STYLE => field!(view_style, value.clone()),
                keys::OPTION_IMAGE_QUALITY => field!(image_quality, value.clone()),
                keys::OPTION_REVERSE_MOUSE_WHEEL => field!(reverse_mouse_wheel, value.clone()),
                keys::OPTION_CUSTOM_IMAGE_QUALITY => field!(
                    custom_image_quality,
                    vec![value.parse::<f64>().unwrap_or(50.0) as i32]
                ),
                keys::OPTION_VIEW_ONLY => field!(view_only.v, value == "Y"),
                keys::OPTION_SHOW_REMOTE_CURSOR => field!(show_remote_cursor.v, value == "Y"),
                keys::OPTION_FOLLOW_REMOTE_CURSOR => field!(follow_remote_cursor.v, value == "Y"),
                keys::OPTION_FOLLOW_REMOTE_WINDOW => field!(follow_remote_window.v, value == "Y"),
                keys::OPTION_SHOW_QUALITY_MONITOR => field!(show_quality_monitor.v, value == "Y"),
                keys::OPTION_DISABLE_AUDIO => field!(disable_audio.v, value == "Y"),
                keys::OPTION_DISABLE_CLIPBOARD => field!(disable_clipboard.v, value == "Y"),
                keys::OPTION_LOCK_AFTER_SESSION_END => {
                    field!(lock_after_session_end.v, value == "Y")
                }
                keys::OPTION_TERMINAL_PERSISTENT => field!(terminal_persistent.v, value == "Y"),
                keys::OPTION_PRIVACY_MODE => {
                    // Privacy acknowledgements update session state even for automatic requests.
                    if let Some(src) = source {
                        target.privacy_mode.v = src.privacy_mode.v;
                        if let Some(impl_key) = src.options.get("privacy-mode-impl-key") {
                            target
                                .options
                                .insert("privacy-mode-impl-key".to_owned(), impl_key.clone());
                        } else {
                            target.options.remove("privacy-mode-impl-key");
                        }
                    }
                }
                _ => {
                    if unchanged.is_some_and(|old| old.options.get(key) != target.options.get(key))
                    {
                        continue;
                    }
                    let is_switch =
                        matches!(key, keys::OPTION_I444 | keys::OPTION_SWAP_LEFT_RIGHT_MOUSE);
                    let value = if let Some(src) = source {
                        src.options.get(key).cloned()
                    } else if is_switch && value != "Y" {
                        None
                    } else {
                        Some(value.clone())
                    };
                    if let Some(value) = value {
                        target.options.insert(key.to_owned(), value);
                    } else {
                        target.options.remove(key);
                    }
                }
            }
        }
    }

    pub(super) fn with_decoding_preferences(
        &self,
        mut decoding: SupportedDecoding,
        config: &config::PeerConfig,
    ) -> SupportedDecoding {
        if self.0.contains_key(keys::OPTION_CODEC_PREFERENCE) {
            decoding.prefer = match config
                .options
                .get(keys::OPTION_CODEC_PREFERENCE)
                .map(String::as_str)
            {
                Some("vp8") => PreferCodec::VP8,
                Some("vp9") => PreferCodec::VP9,
                Some("av1") => PreferCodec::AV1,
                Some("h264") => PreferCodec::H264,
                Some("h265") => PreferCodec::H265,
                _ => PreferCodec::Auto,
            }
            .into();
        }
        if self.0.contains_key(keys::OPTION_I444) {
            decoding.prefer_chroma = if config
                .options
                .get(keys::OPTION_I444)
                .is_some_and(|v| v == "Y")
            {
                Chroma::I444.into()
            } else {
                Chroma::I420.into()
            };
        }
        decoding
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn defaults(options: serde_json::Value) -> DisplayDefaults {
        let defaults = serde_json::from_value(serde_json::json!({ "options": options })).unwrap();
        DisplayDefaults::from_config(&defaults)
    }

    #[test]
    fn explicit_defaults_override_saved_values_and_unset_values_fall_back() {
        let defaults = defaults(serde_json::json!({
            "image_quality": "best",
            "show_quality_monitor": "N",
            "privacy_mode": "N"
        }));
        let mut peer = config::PeerConfig::default();
        peer.image_quality = "low".to_owned();
        peer.view_style = "original".to_owned();
        peer.show_quality_monitor.v = true;
        peer.privacy_mode.v = true;

        defaults.apply(&mut peer);

        assert_eq!(peer.image_quality, "best");
        assert_eq!(peer.view_style, "original");
        assert!(!peer.show_quality_monitor.v);
        assert!(!peer.privacy_mode.v);
        assert!(!defaults.should_enable_privacy_mode(true, true));
    }

    #[test]
    fn saving_session_metadata_keeps_device_fallbacks() {
        let defaults =
            defaults(serde_json::json!({ "disable_audio": "N", "view_style": "adaptive" }));
        let mut device = config::PeerConfig::default();
        device.disable_audio.v = true;
        device.view_style = "original".to_owned();
        let mut session = device.clone();
        defaults.apply(&mut session);
        let mut saved = session.clone();
        saved.info.hostname = "New hostname".to_owned();

        defaults.restore_device_options(&mut saved, &device, &session);

        assert_eq!(saved.info.hostname, "New hostname");
        assert_eq!(saved.view_style, "original");
        assert!(saved.disable_audio.v);
    }

    #[test]
    fn codec_and_true_color_defaults_reach_decoder_negotiation() {
        let defaults = defaults(serde_json::json!({ "codec-preference": "vp9", "i444": "N" }));
        let mut peer = config::PeerConfig::default();
        peer.options.insert("i444".to_owned(), "Y".to_owned());
        defaults.apply(&mut peer);
        let decoding = SupportedDecoding {
            prefer: PreferCodec::VP8.into(),
            prefer_chroma: Chroma::I444.into(),
            ..Default::default()
        };

        let decoding = defaults.with_decoding_preferences(decoding, &peer);

        assert_eq!(decoding.prefer.enum_value(), Ok(PreferCodec::VP9));
        assert_eq!(decoding.prefer_chroma.enum_value(), Ok(Chroma::I420));
    }
}
