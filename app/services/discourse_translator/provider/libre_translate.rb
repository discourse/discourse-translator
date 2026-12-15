# frozen_string_literal: true

module DiscourseTranslator
  module Provider
    class LibreTranslate < BaseProvider
      REQUEST_ERRORS =
        if defined?(FinalDestination::RequestError)
          [FinalDestination::RequestError]
        else
          [
            SocketError,
            SystemCallError,
            IOError,
            Timeout::Error,
            OpenSSL::SSL::SSLError,
            Net::ProtocolError,
          ]
        end
      private_constant :REQUEST_ERRORS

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
        zh_CN: "zh",
        zh_TW: "zh",
        tr_TR: "tr",
        pt_BR: "pt",
        pl_PL: "pl",
        no_NO: "no",
        nb_NO: "no",
        fa_IR: "fa",
      }

      def self.translate_uri
        SiteSetting.translator_libretranslate_endpoint + "/translate"
      end

      def self.detect_uri
        SiteSetting.translator_libretranslate_endpoint + "/detect"
      end

      def self.support_uri
        SiteSetting.translator_libretranslate_endpoint + "/languages"
      end

      def self.access_token_key
        "libretranslate-translator"
      end

      def self.access_token
        SiteSetting.translator_libretranslate_api_key
      end

      def self.detect!(topic_or_post)
        res =
          result(
            detect_uri,
            q: ActionController::Base.helpers.strip_tags(text_for_detection(topic_or_post)),
          )
        !res.empty? ? res[0]["language"] : "en"
      end

      def self.translate_supported?(source, target)
        lang = SUPPORTED_LANG_MAPPING[target]
        res = get(support_uri)
        res.any? { |obj| obj["code"] == source } && res.any? { |obj| obj["code"] == lang }
      end

      def self.translate_post!(post, target_locale_sym = I18n.locale, opts = {})
        raw = opts.key?(:raw) ? opts[:raw] : !opts[:cooked]
        text = text_for_translation(post, raw:)

        detected_lang = detect(post)

        send_for_translation(text, detected_lang, target_locale_sym)
      end

      def self.translate_topic!(topic, target_locale_sym = I18n.locale)
        detected_lang = detect(topic)
        text = text_for_translation(topic)
        send_for_translation(text, detected_lang, target_locale_sym)
      end

      def self.translate_text!(text, target_locale_sym = I18n.locale)
        # Unsupported - see https://libretranslate.com/docs/#/translate/post_translate
        # requires a source language
        raise TranslatorError.new(I18n.t("translator.not_supported"))
      end

      def self.get(url)
        parse_response { FinalDestination::HTTP.get_response(URI(url)) }
      end

      def self.result(url, body)
        parse_response do
          FinalDestination::HTTP.post(
            URI(url),
            URI.encode_www_form(body.merge(api_key: access_token)),
            { "Content-Type" => "application/x-www-form-urlencoded" },
          )
        end
      end

      private

      def self.parse_response
        response = yield
        raise TranslatorError.new("HTTP #{response.code}") if response.code.to_i != 200
        JSON.parse(response.body)
      rescue JSON::ParserError, *REQUEST_ERRORS
        raise TranslatorError.new(I18n.t("translator.not_available")), cause: nil
      end
      private_class_method :parse_response

      def self.send_for_translation(text, source_locale, target_locale)
        res =
          result(
            translate_uri,
            q: text,
            source: source_locale,
            target: SUPPORTED_LANG_MAPPING[target_locale],
            format: "html",
          )
        res["translatedText"]
      end
    end
  end
end
