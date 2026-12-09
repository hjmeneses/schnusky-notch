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
    int    option_2_value = 2; string option_2_label = "Isla iPhone (pastilla, medidas de iPhone)";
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

// Filo blanco fino por dentro del contorno, más fuerte del lado de la luz.
// En el notch el borde de arriba coincide con el del lienzo, así que solo se ve abajo y en las orejas.
uniform float rim<
    string label = "Filo de luz";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 1.0; float step = 0.01;
> = 0.0;

// De dónde viene la luz del filo y del brillo: 270 = de arriba (Tahoe), 90 = de abajo (iOS 26,
// como la isla expandida de la búsqueda). 0 = de la derecha.
uniform float light_angle<
    string label = "Dirección de la luz (°)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 360.0; float step = 1.0;
> = 270.0;

// Aclara el cuerpo hacia el lado de la luz, con un gris frío: el negro deja de ser plano y se lee
// como vidrio oscuro. Con brillo en 0 el cuerpo es body_color sin cambios.
uniform float gloss<
    string label = "Brillo del cuerpo";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 1.0; float step = 0.01;
> = 0.0;

// Contorno por fuera de la forma, como la isla en la pantalla de bloqueo sobre fondo negro
uniform float outline_width<
    string label = "Contorno (px)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 12.0; float step = 0.1;
> = 0.0;

uniform float4 outline_color = {0.17, 0.17, 0.17, 1.0};

uniform float shadow_opacity<
    string label = "Sombra";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 1.0; float step = 0.01;
> = 0.0;

uniform float shadow_size<
    string label = "Tamaño de la sombra (px)";
    string widget_type = "slider";
    float minimum = 1.0; float maximum = 200.0; float step = 0.5;
> = 24.0;

// La cámara del iPhone: una pastilla del color del cuerpo sin brillo, del tamaño de la isla en
// reposo. Solo se distingue cuando el cuerpo tiene brillo. Schnusky Shader Dock escribe su tamaño;
// con ancho 0 no se dibuja.
uniform float camera<
    string label = "Cámara";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 1.0; float step = 0.01;
> = 1.0;

uniform float cam_w<
    string label = "Ancho de la cámara (px)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 600.0; float step = 0.5;
> = 0.0;

uniform float cam_h<
    string label = "Alto de la cámara (px)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 200.0; float step = 0.5;
> = 0.0;

uniform float cam_top<
    string label = "Margen de la cámara (px)";
    string widget_type = "slider";
    float minimum = 0.0; float maximum = 500.0; float step = 0.5;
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
    // Afuera, la resta da distancias de menos cerca de las dos puntas de la oreja, y la sombra
    // dibujaba ahí un círculo fantasma. A la derecha de la oreja lo más cercano es la punta de
    // arriba (hw, 0); debajo, la que toca el cuerpo (bw, rt).
    if (rt > 0.01 && q.x > hw)
        d_ear = length(q - float2(hw, 0.0));
    else if (rt > 0.01 && q.y > rt)
        d_ear = length(q - float2(bw, rt));

    return min(d_body, d_ear);
}

// Distancia a la forma activa (notch o pastilla); p relativo al centro del borde de arriba
float shapeD(float2 p, float w, float h)
{
    if (notch_style >= 1) {
        float r = min(radius_bottom, min(0.5 * w, 0.5 * h));
        return sdRoundBox(p - float2(0.0, 0.5 * h), float2(0.5 * w, 0.5 * h), r);
    }
    return sdNotch(p, w, h, radius_top, radius_bottom);
}

float4 over(float4 top_c, float4 bottom_c)
{
    float a = top_c.a + bottom_c.a * (1.0 - top_c.a);
    float3 rgb = (top_c.rgb * top_c.a + bottom_c.rgb * bottom_c.a * (1.0 - top_c.a)) / max(a, 0.0001);
    return float4(rgb, a);
}

float4 mainImage(VertData v_in) : TARGET
{
    float2 uv = v_in.uv;
    float4 c = image.Sample(textureSampler, uv);

    float2 pos = uv * uv_size;
    float cx = notch_x * 0.01 * uv_size.x;
    float2 p = pos - float2(cx, notch_top);
    float w = max(notch_w, 0.0);
    float h = max(notch_h, 0.0);
    if (w < 0.5 || h < 0.5 || notch_alpha <= 0.0)
        return float4(0.0, 0.0, 0.0, 0.0);

    float d = shapeD(p, w, h);
    float feather = max(edge_feather, 1.0);
    float ow = max(outline_width, 0.0);
    float reach = max(ow, (shadow_opacity > 0.0) ? 2.0 * shadow_size : 0.0) + feather + 1.0;
    if (d > reach)
        return float4(0.0, 0.0, 0.0, 0.0);

    // Normal del contorno por diferencias centrales, para que la luz dependa del lado
    float2 ex = float2(1.0, 0.0);
    float2 ey = float2(0.0, 1.0);
    float2 grad = float2(shapeD(p + ex, w, h) - shapeD(p - ex, w, h), shapeD(p + ey, w, h) - shapeD(p - ey, w, h));
    float2 n = grad / max(length(grad), 0.0001);
    float ang = radians(light_angle);
    float2 L = float2(cos(ang), sin(ang));      // y hacia abajo, como el lienzo

    // Sombra: la forma desplazada un poco hacia abajo y difuminada
    float4 col = float4(0.0, 0.0, 0.0, 0.0);
    if (shadow_opacity > 0.0) {
        float ds = shapeD(p - float2(0.0, 0.25 * shadow_size), w, h);
        float fall = 1.0 - smoothstep(0.0, shadow_size, ds);
        col = float4(0.0, 0.0, 0.0, shadow_opacity * fall * fall);
    }

    // Contorno: una banda de ancho ow justo afuera de la forma
    if (ow > 0.0) {
        float dr = abs(d - 0.5 * ow) - 0.5 * ow;
        float a_o = saturate(0.5 - dr / feather) * outline_color.a;
        col = over(float4(outline_color.rgb, a_o), col);
    }

    // Cuerpo: brillo frío hacia el lado de la luz
    float3 body = body_color.rgb;
    float2 pn = (p - float2(0.0, 0.5 * h)) / max(float2(0.5 * w, 0.5 * h), float2(1.0, 1.0));
    float g = saturate(dot(pn, L) * 0.5 + 0.5);
    body = body + gloss * (0.06 + 0.22 * smoothstep(0.3, 1.0, g)) * float3(0.55, 0.62, 0.75);

    // Cámara: vuelve al color del cuerpo sin brillo
    if (cam_w > 0.5 && cam_h > 0.5 && camera > 0.0) {
        float rc = 0.5 * min(cam_w, cam_h);
        float dc = sdRoundBox(pos - float2(cx, cam_top + 0.5 * cam_h), float2(0.5 * cam_w, 0.5 * cam_h), rc);
        body = lerp(body, body_color.rgb, camera * saturate(0.5 - dc));
    }

    // Filo de luz por dentro del contorno, más fuerte del lado de la luz
    float edge_line = 1.0 - smoothstep(0.0, 1.5, -d);
    float side = lerp(0.35, 1.0, saturate(dot(n, L) * 0.5 + 0.5));
    body = saturate(body + rim * 0.45 * edge_line * side);

    // El contenido de la escena va encima del cuerpo (alfa normal, no premultiplicado)
    float4 inner = over(c, float4(body, body_color.a));
    inner.a *= saturate(0.5 - d / feather);
    col = over(inner, col);

    col.a *= notch_alpha;
    return col;
}
