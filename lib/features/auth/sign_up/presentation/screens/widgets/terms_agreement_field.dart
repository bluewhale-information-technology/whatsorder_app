import 'package:material_ui/material_ui.dart';
import 'package:whats_order/core/localization/app_localizations.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../../../settings/presentation/screens/terms_conditions_screen.dart';

/// "I agree to the Terms & Conditions" checkbox. It is a [FormField], so the
/// surrounding [Form] fails validation until the box is ticked.
class TermsAgreementField extends FormField<bool> {
  TermsAgreementField({super.key})
    : super(
        initialValue: false,
        validator: (v) => v == true ? null : 'terms_required',
        builder: (field) {
          final context = field.context;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox.square(
                    dimension: 24,
                    child: Checkbox(
                      value: field.value,
                      isError: field.hasError,
                      activeColor: AppColors.primaryGreenTint,
                      onChanged: (v) => field.didChange(v ?? false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      children: [
                        GestureDetector(
                          onTap: () => field.didChange(!(field.value ?? false)),
                          child: Text(
                            context.tr('i_agree_to'),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const TermsConditionsScreen(),
                            ),
                          ),
                          child: Text(
                            context.tr('terms_conditions'),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.primaryGreenTint,
                              decoration: TextDecoration.underline,
                              decorationColor: AppColors.primaryGreenTint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (field.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    context.tr(field.errorText!),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.danger,
                    ),
                  ),
                ),
            ],
          );
        },
      );
}
