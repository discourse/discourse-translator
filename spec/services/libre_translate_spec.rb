# frozen_string_literal: true

RSpec.describe DiscourseTranslator::Provider::LibreTranslate do
  let(:api_key) { "12345" }

  before { SiteSetting.translator_libretranslate_endpoint = "http://localhost:5000" }

  describe ".access_token" do
    describe "when set" do
      api_key = "12345"
      before { SiteSetting.translator_libretranslate_api_key = api_key }

      it "returns back translator_libretranslate_api_key" do
        expect(described_class.access_token).to eq(api_key)
      end
    end
  end

  describe ".translate_supported?" do
    it "reports an unavailable provider when the language request times out" do
      stub_request(:get, "http://localhost:5000/languages").to_raise(Net::ReadTimeout)

      expect { described_class.translate_supported?("en", :fr) }.to raise_error(
        DiscourseTranslator::Provider::TranslatorError,
        I18n.t("translator.not_available"),
      )
    end

    it "equates source language to target" do
      source = "en"
      target = :fr

      data = [{ code: "en" }, { code: "fr" }]

      stub_request(:get, "http://localhost:5000/languages").to_return(
        status: 200,
        body: data.to_json,
      )
      expect(described_class.translate_supported?(source, target)).to be true
    end
  end

  describe ".translate" do
    fab!(:post)

    before do
      SiteSetting.translator_libretranslate_api_key = api_key
      stub_request(:get, "http://localhost:5000/languages").to_return(
        status: 200,
        body: [{ code: "de" }, { code: "en" }].to_json,
      )
    end

    it "truncates text for translation to max_characters_per_translation setting" do
      SiteSetting.max_characters_per_translation = 50
      post.set_detected_locale("de")
      body = { q: post.cooked, source: "de", target: "en", format: "html", api_key: api_key }

      translated_text = "hur dur hur dur"
      # https://publicapi.dev/libre-translate-api
      stub_request(:post, "http://localhost:5000/translate").with(
        body: URI.encode_www_form(body),
        headers: {
          "Content-Type" => "application/x-www-form-urlencoded",
        },
      ).to_return(status: 200, body: %{ { "translatedText": "#{translated_text}"} })

      expect(described_class.translate(post)).to eq(["de", translated_text])
    end
  end
end
