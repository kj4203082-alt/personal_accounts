import '../../core/strings.dart';
import '../../data/models/enums.dart';

/// Differences between sections (hawala and khoraka).
class SectionConfig {
  const SectionConfig({
    required this.section,
    required this.title,
    required this.currencies,
    required this.basePath,
    required this.hasCommission,
    required this.descriptionLabel,
  });
  final Section section;
  final String title;
  final List<Currency> currencies;
  final String basePath;
  final bool hasCommission;
  final String descriptionLabel;
}

const hawalaConfig = SectionConfig(
  section: Section.hawala,
  title: Strings.hawala,
  currencies: Currency.values,
  basePath: '/hawala',
  hasCommission: true,
  descriptionLabel: Strings.description,
);

const khorakaConfig = SectionConfig(
  section: Section.khoraka,
  title: Strings.khoraka,
  currencies: [Currency.afn],
  basePath: '/khoraka',
  hasCommission: false,
  descriptionLabel: Strings.khorakaDescription,
);

const sectionConfigs = [hawalaConfig, khorakaConfig];
