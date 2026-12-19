// GERADO AUTOMATICAMENTE POR tools/whitelabel.py - NÃO EDITE DIRETAMENTE
// Marca ativa: asolucao (A Solução)

import 'package:flutter/material.dart';
import 'package:traccar_manager/core/models/support_channel.dart';

class AppConfig {
  static const String brandId = "asolucao";
  static const String appName = "A Solução";
  static const String appShortName = "A Solução";
  static const String applicationId = "com.asolucao.rastreamento";
  static const String versionName = "1.2.0";
  static const int versionCode = 3;
  
  static const String defaultServerUrl = "https://live.asolucaotravademodulo.com.br";

  // Mapas (troque por um provedor licenciado em produção, se necessário)
  static const String mapDarkTileUrl = "https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}";
  static const String mapLightTileUrl = "https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}";
  static const String mapSatelliteTileUrl = "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}";
  static const String mapDarkOverlayUrl = "https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}";
  static const String mapLightOverlayUrl = "https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Reference/MapServer/tile/{z}/{y}/{x}";
  static const String mapSatelliteOverlayUrl = "https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}";
  static const String mapAttribution = "© Esri, HERE, Garmin, OSM contributors";
  static const String mapSatelliteAttribution = "© Esri, Maxar, Earthstar Geographics";

  // Google Maps (Maps SDK + Street View Static). Configure por cliente.
  static const String googleMapsApiKey = "AIzaSyAy67SeS7eseZV_--Uem3GSy5quu4ybZr4";

  // Cores da Marca
  static const Color primaryColor = Color(0xFFF5EA03);
  static const Color primaryVariant = Color(0xFFD9CF00);
  static const Color secondaryColor = Color(0xFF7AA7FF);
  static const Color darkBackground = Color(0xFF0A0A08);
  static const Color surfaceColor = Color(0xFF12110E);
  static const Color cardColor = Color(0xFF191814);
  static const Color borderColor = Color(0xFF2A2822);
  static const Color accentGreen = Color(0xFF45D483);
  static const Color accentRed = Color(0xFFFF6157);
  static const Color accentOrange = Color(0xFFF5B544);
  static const Color textPrimary = Color(0xFFF2EEE3);
  static const Color textSecondary = Color(0xFFA6A196);

  // Assets de Marca
  static const String logoAsset = "assets/brand/logo.png";
  static const String iconAsset = "assets/brand/icon.png";

  // Informações de Contato e Suporte
  static const String companyName = "A Solução Trava de Módulo";
  static const String supportPhone = "(11) 3975-3990";
  static const String supportWhatsapp = "551139753990";
  static const String whatsappMessage = "Olá! Sou cliente A Solução Trava de Módulo e preciso de suporte com o aplicativo.";
  static const String supportEmail = "adm@cofredemodulo.com.br";
  static const String website = "https://asolucaotravademodulo.com.br";
  static const String termsUrl = "https://asolucaotravademodulo.com.br/termos/";
  static const String privacyUrl = "https://asolucaotravademodulo.com.br/privacidade/";
  static const String accountDeletionUrl = "https://asolucaotravademodulo.com.br/exclusao-de-conta/";
  static const String supportHours = "Seg. a sex., 08h às 18h";

  static const List<SupportChannel> supportChannels = [
    SupportChannel(type: "whatsapp", label: "WhatsApp", value: "(11) 3975-3990", target: "551139753990", enabled: true),
    SupportChannel(type: "whatsapp", label: "WhatsApp alternativo", value: "(11) 94012-0936", target: "5511940120936", enabled: true),
    SupportChannel(type: "email", label: "E-mail", value: "adm@cofredemodulo.com.br", target: "adm@cofredemodulo.com.br", enabled: true),
    SupportChannel(type: "website", label: "Site", value: "asolucaotravademodulo.com.br", target: "https://asolucaotravademodulo.com.br", enabled: true),
    SupportChannel(type: "link", label: "Instagram", value: "@travademoduloasolucao", target: "https://www.instagram.com/travademoduloasolucao/", enabled: true),
  ];

  // Funcionalidades Habilitadas
  static const bool enableRemoteLock = true;
  static const bool enableRouteReplay = true;
  static const bool enableGeofences = true;
  static const bool enableReports = true;
  static const bool enableBiometrics = true;
  static const bool enableVehicleIcons = true;
}
