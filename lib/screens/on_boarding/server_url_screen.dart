import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:plane/config/server_config.dart';
import 'package:plane/provider/provider_list.dart';
import 'package:plane/screens/on_boarding/on_boarding_screen.dart';
import 'package:plane/services/shared_preference_service.dart';
import 'package:plane/utils/enums.dart';
import 'package:plane/widgets/custom_button.dart';
import 'package:plane/widgets/custom_text.dart';
import 'package:plane/widgets/loading_widget.dart';

/// Asks for the address of the Plane server, checks it and saves it.
///
/// Shown on first launch (before sign-in), and from Settings or the sign-in
/// screens to change server ([changing]). Choosing a different server signs
/// out and clears the session cookie.
class ServerUrlScreen extends ConsumerStatefulWidget {
  const ServerUrlScreen({this.changing = false, super.key});

  final bool changing;

  @override
  ConsumerState<ServerUrlScreen> createState() => _ServerUrlScreenState();
}

class _ServerUrlScreenState extends ConsumerState<ServerUrlScreen> {
  late final TextEditingController controller =
      TextEditingController(text: ServerConfig.suggestedUrl);
  bool checking = false;
  String? error;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final url = ServerConfig.normalize(controller.text);
    if (url == null) {
      setState(() => error = 'Enter a valid server address, '
          'for example https://plane.example.com');
      return;
    }
    controller.text = url;
    if (widget.changing && url == ServerConfig.url) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      checking = true;
      error = null;
    });
    try {
      await ServerConfig.verify(url);
    } on ServerUrlException catch (e) {
      if (!mounted) return;
      setState(() {
        checking = false;
        error = e.message;
      });
      return;
    }
    if (!mounted) return;

    // A different server: sign out and drop the session cookie (in the
    // preferences and in the web views) before switching.
    ProviderList.clear(ref: ref);
    await SharedPrefrenceServices.clearSession();
    await ServerConfig.save(SharedPrefrenceServices.instance, url);
    await ref.read(ProviderList.configProvider.notifier).getConfig();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const OnBoardingScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = ref.watch(ProviderList.themeProvider);
    final theme = themeProvider.themeManager;
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        body: LoadingWidget(
          loading: checking,
          widgetClass: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(left: 16, right: 16, top: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SvgPicture.asset('assets/svg_images/logo.svg'),
                  const SizedBox(height: 30),
                  CustomText(
                    widget.changing ? 'Change Plane server' : 'Your Plane server',
                    type: FontStyle.H4,
                    fontWeight: FontWeightt.Semibold,
                    color: theme.primaryTextColor,
                  ),
                  const SizedBox(height: 10),
                  CustomText(
                    'Enter the address of your Plane instance, the same one '
                    'you open in the browser.',
                    type: FontStyle.Small,
                    color: theme.tertiaryTextColor,
                    maxLines: 4,
                  ),
                  const SizedBox(height: 20),
                  CustomText(
                    'Server URL',
                    type: FontStyle.Small,
                    color: theme.tertiaryTextColor,
                  ),
                  const SizedBox(height: 5),
                  TextField(
                    key: const Key('server_url_field'),
                    controller: controller,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) => _submit(),
                    decoration: theme.textFieldDecoration.copyWith(
                      hintText: 'https://plane.example.com',
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    CustomText(
                      error!,
                      type: FontStyle.Small,
                      color: theme.textErrorColor,
                      maxLines: 6,
                    ),
                  ],
                  if (widget.changing) ...[
                    const SizedBox(height: 10),
                    CustomText(
                      'Changing the server signs you out.',
                      type: FontStyle.Small,
                      color: theme.tertiaryTextColor,
                    ),
                  ],
                  const SizedBox(height: 30),
                  Button(text: 'Continue', ontap: checking ? null : _submit),
                  if (widget.changing) ...[
                    const SizedBox(height: 20),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: CustomText(
                          'Cancel',
                          type: FontStyle.Small,
                          fontWeight: FontWeightt.Semibold,
                          color: theme.placeholderTextColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Server: plane.example.com · Change" line for the sign-in screens.
class ServerInfoRow extends ConsumerWidget {
  const ServerInfoRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(ProviderList.themeProvider).themeManager;
    final host = Uri.tryParse(ServerConfig.url ?? '')?.host ?? '';
    return Row(
      children: [
        Flexible(
          child: CustomText(
            'Server: ${host.isEmpty ? 'not set' : host}',
            type: FontStyle.Small,
            color: theme.tertiaryTextColor,
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          key: const Key('change_server'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const ServerUrlScreen(changing: true))),
          child: CustomText(
            'Change',
            type: FontStyle.Small,
            fontWeight: FontWeightt.Semibold,
            color: theme.primaryColour,
          ),
        ),
      ],
    );
  }
}
