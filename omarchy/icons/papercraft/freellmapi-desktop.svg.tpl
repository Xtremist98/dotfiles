<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>FreeLLMAPI</title>
  <desc>A dark rounded card holding a broken ring in the main color around a pale center dot, each piece with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ accent }}"/>
      <stop offset="1" stop-color="{{ accent }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The card; one hard shadow, as Hype's slides. -->
    <rect x="88" y="88" width="336" height="336" rx="56" fill="{{ icon_shadow }}" transform="translate(0 10)"/>
    <rect x="88" y="88" width="336" height="336" rx="56" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <!-- The broken ring; one hard shadow. -->
    <path d="M365.73 248.33A110 110 0 1 1 259.84 146.07" fill="none" stroke="{{ icon_shadow }}" stroke-width="28" transform="translate(0 8)"/>
    <path d="M365.73 248.33A110 110 0 1 1 259.84 146.07" fill="none" stroke="url(#main)" stroke-width="28"/>
    <!-- The center dot; one hard shadow. -->
    <circle cx="256" cy="256" r="58" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <circle cx="256" cy="256" r="58" fill="{{ icon_paper }}"/>
  </g>
</svg>
