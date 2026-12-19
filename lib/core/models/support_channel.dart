/// Canal de atendimento configurado pela marca (build-time).
///
/// `value` é o texto exibido; `target` é o dado usado para abrir o app
/// externo (telefone/e-mail/URL). O fallback para `value` cobre configurações
/// antigas que só tinham o número ou o endereço.
class SupportChannel {
  const SupportChannel({
    required this.type,
    required this.label,
    required this.value,
    this.target,
    this.enabled = true,
  });

  final String type;
  final String label;
  final String value;
  final String? target;
  final bool enabled;

  String get actionTarget =>
      (target == null || target!.isEmpty) ? value : target!;
}
