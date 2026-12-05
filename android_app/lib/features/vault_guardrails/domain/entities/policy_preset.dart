/// Preset guardrail profiles for common risk tolerances.
class PolicyPreset {
  const PolicyPreset({
    required this.id,
    required this.name,
    required this.description,
    required this.autoExecuteLimitSats,
    required this.perTxLimitSats,
    required this.dailyCapSats,
    required this.cooldownSeconds,
  });

  final String id;
  final String name;
  final String description;
  final int autoExecuteLimitSats;
  final int perTxLimitSats;
  final int dailyCapSats;
  final int cooldownSeconds;

  static const presets = <PolicyPreset>[
    PolicyPreset(
      id: 'conservative',
      name: 'Conservative DCA',
      description: '10k auto • 25k max • 60k daily',
      autoExecuteLimitSats: 10000,
      perTxLimitSats: 25000,
      dailyCapSats: 60000,
      cooldownSeconds: 45,
    ),
    PolicyPreset(
      id: 'yield',
      name: 'Yield Optimizer',
      description: '20k auto • 50k max • 100k daily',
      autoExecuteLimitSats: 20000,
      perTxLimitSats: 50000,
      dailyCapSats: 100000,
      cooldownSeconds: 30,
    ),
    PolicyPreset(
      id: 'stress',
      name: 'Strict Stress Test',
      description: '5k auto • 15k max • 25k daily',
      autoExecuteLimitSats: 5000,
      perTxLimitSats: 15000,
      dailyCapSats: 25000,
      cooldownSeconds: 60,
    ),
  ];
}
