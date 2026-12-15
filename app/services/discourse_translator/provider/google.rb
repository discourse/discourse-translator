# frozen_string_literal: true

module DiscourseTranslator
  module Provider
    class Google < BaseProvider
      TRANSLATE_URI = "https://www.googleapis.com/language/translate/v2".freeze
      DETECT_URI = "https://www.googleapis.com/language/translate/v2/detect".freeze
      SUPPORT_URI = "https://www.googleapis.com/language/translate/v2/languages".freeze

      # Hash which maps Discourse's locale code to Google Translate's locale code found in
      # https://cloud.google.com/translate/docs/languages
      SUPPORTED_LANG_MAPPING = {
        en: "en",
        en_GB: "en",
        en_US: "en",
        ar: "ar",
        bg: "bg",
        bs_BA: "bs",
        ca: "ca",
        cs: "cs",
        da: "da",
        de: "de",
        el: "el",
        es: "es",
        et: "et",
        fi: "fi",
        fr: "fr",
        he: "iw",
        hi: "hi",
        hr: "hr",
        hu: "hu",
        hy: "hy",
        id: "id",
        it: "it",
        ja: "ja",
        ka: "ka",
        kk: "kk",
        ko: "ko",
        ky: "ky",
        lv: "lv",
        mk: "mk",
        nl: "nl",
        pt: "pt",
        ro: "ro",
        ru: "ru",
        sk: "sk",
        sl: "sl",
        sq: "sq",
        sr: "sr",
        sv: "sv",
        tg: "tg",
        te: "te",
        th: "th",
        uk: "uk",
        uz: "uz",
        zh_CN: "zh-CN",
        zh_TW: "zh-TW",
        tr_TR: "tr",
        pt_BR: "pt",
        pl_PL: "pl",
        no_NO: "no",
        nb_NO: "no",
        fa_IR: "fa",
      }
      CHINESE_LOCALE = "zh"

      def self.access_token_key
        "google-translator"
      end

      def self.access_token
        if SiteSetting.translator_google_api_key.present?
          return SiteSetting.translator_google_api_key
        end
        raise ProblemCheckedTranslationError.new("NotFound: Google Api Key not set.")
      end

      def self.detect!(topic_or_post)
        result(DETECT_URI, q: text_for_detection(topic_or_post))["detections"][0].max do |a, b|
          a.confidence <=> b.confidence
        end[
          "language"
        ]
      end

      def self.translate_supported?(source, target)
        res = result(SUPPORT_URI, target: SUPPORTED_LANG_MAPPING[target])
        supported = res["languages"].any? { |obj| obj["language"] == source }
        return true if supported

        normalized_source = source.split("-").first
        if (source.include?("-") && normalized_source != CHINESE_LOCALE)
          res["languages"].any? { |obj| obj["language"] == normalized_source }
        else
          false
        end
      end

      def self.translate_post!(post, target_locale_sym = I18n.locale, opts = {})
        raw = opts.key?(:raw) ? opts[:raw] : !opts[:cooked]
        text = text_for_translation(post, raw:)
        translate_text!(text, target_locale_sym)
      end

      def self.translate_topic!(topic, target_locale_sym = I18n.locale)
        text = text_for_translation(topic)
        translate_text!(text, target_locale_sym)
      end

      def self.translate_text!(text, target_locale_sym = I18n.locale)
        res = result(TRANSLATE_URI, q: text, target: SUPPORTED_LANG_MAPPING[target_locale_sym])
        res["translations"][0]["translatedText"]
      end

      def self.result(url, body)
        response =
          FinalDestination::HTTP.post(
            URI(url),
            URI.encode_www_form(body.merge(key: access_token)),
            {
              "Referer" => Discourse.base_url,
              "Content-Type" => "application/x-www-form-urlencoded",
            },
          )

        if response.code.to_i != 200
          error =
            begin
              payload = JSON.parse(response.body)
              payload["error"] if payload.is_a?(Hash)
            rescue JSON::ParserError
              nil
            end
          if error.is_a?(Hash)
            ProblemCheckTracker[:translator_error].problem!(
              details: {
                provider: "Google",
                code: response.code.to_i,
                message: "HTTP #{response.code}",
              },
            )
            raise ProblemCheckedTranslationError.new("HTTP #{response.code}")
          end
          raise TranslatorError.new("HTTP #{response.code}")
        end

        data = JSON.parse(response.body).fetch("data")
        ProblemCheckTracker[:translator_error].no_problem!
        data
      end
    end
  end
end
