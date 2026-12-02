import 'package:flutter/material.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';
import '../theme/patient_ui_theme.dart';
import 'patient_network_avatar.dart';

class ProviderCard extends StatelessWidget {
  const ProviderCard({
    super.key,
    required this.provider,
    this.onTap,
    this.compact = false,
    this.selectedService,
  });

  final HealthcareProvider provider;
  final VoidCallback? onTap;
  final bool compact;
  final HomeService? selectedService;

  @override
  Widget build(BuildContext context) {
    final organizations = provider.serviceOrganizationNames.values.toSet();
    final organizationLabel = organizations.length > 1
        ? '${organizations.length} organizations'
        : organizations.isNotEmpty
            ? organizations.first
            : provider.organization;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: PatientUiTheme.border),
          ),
          child: Row(
            children: [
              PatientNetworkAvatar(
                radius: compact ? 25 : 29,
                imageUrl: provider.profilePictureUrl,
                backgroundColor: PatientUiTheme.softPrimary,
                iconColor: PatientUiTheme.primaryDark,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: provider.name),
                          if (provider.isVerified)
                            const WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(
                                  Icons.verified_rounded,
                                  color: PatientUiTheme.primary,
                                  size: 15,
                                ),
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PatientUiTheme.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_providerTypeLabel(provider.type)} · ${provider.specialty}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PatientUiTheme.muted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        _Meta(
                          icon: provider.reviewCount > 0 ? Icons.star_rounded : Icons.info_outline_rounded,
                          text: provider.reviewCount > 0
                              ? '${provider.rating.toStringAsFixed(1)} (${provider.reviewCount})'
                              : 'No ratings yet',
                        ),
                        _Meta(
                          icon: Icons.payments_outlined,
                          text: 'EGP ${provider.priceFor(selectedService).toStringAsFixed(2)}',
                        ),
                        if (organizationLabel.isNotEmpty)
                          _Meta(
                            icon: Icons.business_outlined,
                            text: organizationLabel,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              const Icon(
                Icons.chevron_right_rounded,
                color: PatientUiTheme.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: PatientUiTheme.muted),
        const SizedBox(width: 3),
        Text(
          text,
          style: const TextStyle(
            color: PatientUiTheme.muted,
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}


String _providerTypeLabel(ProviderType type) {
  switch (type) {
    case ProviderType.all:
      return 'Healthcare Provider';
    case ProviderType.doctor:
      return 'Doctor';
    case ProviderType.nurse:
      return 'Nurse';
    case ProviderType.physiotherapist:
      return 'Physiotherapist';
    case ProviderType.labTechnician:
      return 'Lab Technician';
  }
}
