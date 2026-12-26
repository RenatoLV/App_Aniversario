import 'dart:async';
import 'package:flutter/material.dart';
import 'house_day_cycle.dart';
import 'patio_weather.dart';

class PatioWeatherBar extends StatelessWidget {
  const PatioWeatherBar({
    super.key,
    required this.weather,
    required this.light,
    this.preview,
  });

  /// The sky being tried out, instead of the real one.
  final String? preview;
  final PatioWeather weather;
  final HouseLight light;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: weather,
    builder: (context, _) {
      final data = weather.conditions;
      final text = preview != null
          ? 'Vista previa: $preview'
          : data == null
          ? (weather.busy ? 'Buscando clima…' : 'Clima no disponible')
          : '${data.label} · ${data.temperature.round()} °C${weather.cached ? ' · guardado' : ''}';
      final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
      final city = PopupMenuButton<PatioCity>(
        key: const ValueKey('patio-city'),
        tooltip: 'Cambiar ciudad del clima',
        initialValue: weather.city,
        onSelected: (city) => unawaited(weather.setCity(city)),
        itemBuilder: (_) => [
          for (final city in PatioCity.values)
            PopupMenuItem(value: city, child: Text(city.label)),
        ],
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_on_outlined, size: 16),
              const SizedBox(width: 3),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    weather.city.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              const Icon(Icons.expand_more, size: 16),
            ],
          ),
        ),
      );
      final bar = Row(
        children: [
          if (!large) Flexible(flex: 3, child: city),
          Expanded(
            flex: 4,
            child: Text(
              '${light.label} · $text',
              style: const TextStyle(fontSize: 12),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline_rounded, size: 18),
            tooltip: 'Acerca del clima',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                scrollable: true,
                title: const Text('Clima del patio'),
                content: Text(
                  'Datos meteorológicos: Open-Meteo (open-meteo.com).\n\n'
                  'Se consulta la ciudad elegida cada 15 minutos, sin usar tu ubicación GPS. '
                  'El patio refleja la hora de tu teléfono.\n\n'
                  '${data == null ? 'No hay datos guardados. Puedes jugar sin conexión.' : 'Última consulta: ${data.fetchedAt.toLocal().hour.toString().padLeft(2, '0')}:${data.fetchedAt.toLocal().minute.toString().padLeft(2, '0')}. Si falla la conexión, se conserva ese clima y se indica como guardado.'}',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Listo'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
      if (!large) return bar;
      // With large text the city gets its own line instead of shrinking.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [city, bar],
      );
    },
  );
}
