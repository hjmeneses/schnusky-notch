// Notch / isla dinámica para OBS Studio (plugin obs-shaderfilter, modo "User-defined shader")
//
// Aplícalo a una escena aparte del tamaño del lienzo (por ejemplo "Notch") que tenga adentro el
// contenido del notch: texto, iconos, la portada... El shader recorta esa escena con la forma del
// notch y pone el cuerpo negro detrás. Luego agrega la escena "Notch" encima de tus escenas.
// Así el contenido nunca se sale de la forma: cuando el notch crece, el contenido "aparece".
//
// El tamaño y los radios los anima notch.lua con resortes; a mano también se pueden mover.

uniform int notch_style<
    string label = "Estilo";
    string widget_type = "select";
    int    option_0_value = 0; string option_0_label = "Notch (pegado arriba, con orejas)";
    int    option_1_value = 1; string option_1_label = "Isla (pastilla flotante)";
> = 0;

uniform float notch_x<
    string label = "Centro X (%)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 100.0; float step = 0.1;
> = 50.0;

// Notch: déjalo en 0 (pegado al borde). Isla: la separación desde arriba.
uniform float notch_top<
    string label = "Margen superior (px)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 500.0; float step = 0.5;
> = 0.0;

// En el estilo notch, el ancho incluye las orejas.
uniform float notch_w<
    string label = "Ancho (px)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 2000.0; float step = 0.5;
> = 276.0;

uniform float notch_h<
    string label = "Alto (px)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 1200.0; float step = 0.5;
> = 45.0;

// Radio de las curvas cóncavas que unen el notch con el borde de arriba. La isla lo ignora.
uniform float radius_top<
    string label = "Orejas (px)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 150.0; float step = 0.5;
> = 9.0;

uniform float radius_bottom<
    string label = "Esquinas de abajo (px)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 300.0; float step = 0.5;
> = 13.5;

uniform float notch_alpha<
    string label = "Opacidad";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 1.0; float step = 0.01;
> = 1.0;

uniform float4 body_color = {0.0, 0.0, 0.0, 1.0};

// Filo blanco fino por dentro del contorno, más fuerte arriba (como la pastilla del Tahoe).
// En el notch el borde de arriba coincide con el del lienzo, así que solo se ve abajo y en las orejas.
uniform float rim<
    string label = "Filo de luz";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 1.0; float step = 0.01;
> = 0.0;

uniform float edge_feather<
    string label = "Suavizado del borde (px)";
    string widget_type = "slider";
    float minimum = 1.0; float maximum = 10.0; float step = 0.1;
> = 1.0;

float sdBox(float2 p, float2 b)
{
    float2 q = abs(p) - b;
    return length(max(q, float2(0.0, 0.0))) + min(max(q.x, q.y), 0.0);
}

float sdRoundBox(float2 p, float2 b, float r)
{
    float2 q = abs(p) - b + float2(r, r);
    return length(max(q, float2(0.0, 0.0))) + min(max(q.x, q.y), 0.0) - r;
}

// Distancia con signo al notch (negativa adentro). p = relativo al centro del borde de arriba.
// La forma es simétrica, así que se trabaja con |x| y basta una oreja.
float sdNotch(float2 p, float w, float h, float rt, float rb)
{
    float hw = 0.5 * w;
    rt = clamp(rt, 0.0, 0.25 * w);
    rt = min(rt, h);
    float bw = hw - rt;                                   // medio ancho del cuerpo, sin las orejas
    rb = clamp(rb, 0.0, min(bw, max(h - rt, 0.0)));

    // Cuerpo: un rectángulo redondeado que sube muy por encima del borde, para que solo se vean
    // redondas las esquinas de abajo.
    float ext = h + 4.0 * rb + 64.0;
    float d_body = sdRoundBox(p - float2(0.0, 0.5 * (h - ext)), float2(bw, 0.5 * (h + ext)), rb);

    // Oreja: el cuadrado [bw, hw] x [0, rt] menos el círculo de radio rt centrado en (hw, rt).
    // Queda una curva cóncava que va de la orilla de arriba (hw, 0) al costado del cuerpo (bw, rt).
    float2 q = float2(abs(p.x), p.y);
    float d_sq = sdBox(q - float2(bw + 0.5 * rt, 0.5 * rt), float2(0.5 * rt, 0.5 * rt));
    float d_circ = length(q - float2(hw, rt)) - rt;
    float d_ear = (rt > 0.01) ? max(d_sq, -d_circ) : 1e6;

    return min(d_body, d_ear);
}

float4 mainImage(VertData v_in) : TARGET
{
    float2 uv = v_in.uv;
    float4 c = image.Sample(textureSampler, uv);

    float2 pos = uv * uv_size;
    float2 p = pos - float2(notch_x * 0.01 * uv_size.x, notch_top);
    float w = max(notch_w, 0.0);
    float h = max(notch_h, 0.0);

    float d;
    if (notch_style == 1) {
        float r = min(radius_bottom, min(0.5 * w, 0.5 * h));
        d = sdRoundBox(p - float2(0.0, 0.5 * h), float2(0.5 * w, 0.5 * h), r);
    } else {
        d = sdNotch(p, w, h, radius_top, radius_bottom);
    }

    float feather = max(edge_feather, 1.0);
    float aa = saturate(0.5 - d / feather) * notch_alpha;
    if (aa <= 0.0 || w < 0.5 || h < 0.5)
        return float4(0.0, 0.0, 0.0, 0.0);

    // Cuerpo con filo de luz: más intenso en la mitad de arriba
    float3 body = body_color.rgb;
    float edge_line = 1.0 - smoothstep(0.0, 1.5, -d);
    float top_k = lerp(1.0, 0.45, saturate(p.y / max(h, 1.0)));
    body = saturate(body + rim * 0.35 * edge_line * top_k);

    // El contenido de la escena va encima del cuerpo (alfa normal, no premultiplicado)
    float a_body = body_color.a;
    float a_out = c.a + a_body * (1.0 - c.a);
    float3 rgb = (c.rgb * c.a + body * a_body * (1.0 - c.a)) / max(a_out, 0.0001);
    return float4(rgb, a_out * aa);
}
