class ControlCommand {
  final String device; // light | fan | door | curtain | mode
  final dynamic value;

  const ControlCommand({
    required this.device,
    required this.value,
  });

  Map<String, dynamic> toJson() => {
        'device': device,
        'value': value,
      };
}