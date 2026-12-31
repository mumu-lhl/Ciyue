import "package:material_ui/material_ui.dart";
import "package:gpt_markdown/gpt_markdown.dart";
import "package:ciyue/src/generated/i18n/app_localizations.dart";

class TermsOfServicePage extends StatelessWidget {
  const TermsOfServicePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.termsOfService)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              // See the Hunspell page: keep the last row clear of the navigation bar.
              bottom: 16 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: SingleChildScrollView(
              child: SelectionArea(
                child: Card(
                  elevation: 0,
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant
                          .withValues(alpha: 0.4),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: GptMarkdown("""
              # Terms of Service

              ## Acceptance of Terms
              
              By using Ciyue, you agree to these Terms of Service.
              
              ## Use of Third-Party Services
              
              Ciyue is a software that integrates with third-party services (e.g., OpenAI, Google Gemini) when you configure certain options. When you use these third-party services within Ciyue, you must comply with their respective Terms of Service and privacy policies.
              
              ## User Responsibility
              
              You are solely responsible for your use of Ciyue, including any consequences arising from such use. We, the maintainers and contributors of Ciyue, are not liable for any issues, damages, or obligations related to your use of Ciyue or its integrated third-party services.
              
              ## Modification of Terms
              
              We reserve the right to update these Terms of Service at any time. Continued use of Ciyue after changes constitutes your acceptance of the updated terms.
              """),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
