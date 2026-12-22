# frozen_string_literal: true

describe DiscourseTranslator::Provider::Amazon, type: :multisite do
  before do
    @original_provider = SiteSetting.provider
    SiteSetting.provider = SiteSettings::LocalProcessProvider.new
  end

  after { SiteSetting.provider = @original_provider }

  describe ".translate_text!" do
    def configure_credentials(region:, key_id:)
      SiteSetting.translator_aws_region = region
      SiteSetting.translator_aws_key_id = key_id
      SiteSetting.translator_aws_secret_access = "secret"
    end

    def stub_translation(region:, key_id:, translated_text:)
      stub_request(:post, "https://translate.#{region}.amazonaws.com/").with(
        headers: {
          "Authorization" => %r{Credential=#{key_id}/},
        },
      ).to_return(body: { TranslatedText: translated_text }.to_json)
    end

    it "uses the credentials and region of the current site" do
      stub_translation(region: "us-east-1", key_id: "defaultkey", translated_text: "default")
      stub_translation(region: "eu-west-1", key_id: "secondkey", translated_text: "second")

      configure_credentials(region: "us-east-1", key_id: "defaultkey")
      expect(described_class.translate_text!("derp")).to eq("default")

      test_multisite_connection("second") do
        configure_credentials(region: "eu-west-1", key_id: "secondkey")
        expect(described_class.translate_text!("derp")).to eq("second")
      end

      expect(described_class.translate_text!("derp")).to eq("default")
    end
  end
end
