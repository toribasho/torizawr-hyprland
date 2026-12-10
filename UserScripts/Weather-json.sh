#!/bin/bash

city=Pulkovo
timezone=+3
cachedir=~/.cache/rbn
cachefile=${0##*/}-$city
cache_ttl=1800

# Set a default state for the force flag
FORCE_REFRESH=false

# Loop through all arguments passed to the script
while [[ $# -gt 0 ]]; do
    case "$1" in
        --force|-f)
            FORCE_REFRESH=true
            shift # Move to the next argument
            ;;
        --city|-c)
            # Example of an argument that takes a value (e.g., --city "New York")
            city="$2"
            shift 2 # Move past the flag and its value
            ;;
        *)
            # Ignore or throw an error for unknown arguments
            echo "Unknown argument: $1" >&2
            shift
            ;;
    esac
done

adjust_time() {
    local time_str="$1"       # e.g., "03:34 PM" or "08:15 AM"
    local offset="$2"         # e.g., "+4", "-5", "4", or "-11"

    # 1. Format the offset nicely for the date command (ensure a +/- sign)
    if [[ ! "$offset" =~ ^[+-] ]]; then
        offset="+$offset"
    fi

    # 2. Use GNU 'date' to parse the string and apply the hour shift
    #    "today 03:34 PM +4 hours" -> computes the new time perfectly
    date -d "today $time_str $offset hours" +"%I:%M %p"
}


if [ ! -d $cachedir ]; then
    mkdir -p $cachedir
fi

if [ ! -f $cachedir/$cachefile ]; then
    touch $cachedir/$cachefile
fi

# Save current IFS
SAVEIFS=$IFS
# Change IFS to new line.
IFS=$'\n'

cacheage=$(($(date +%s) - $(stat -c '%Y' "$cachedir/$cachefile")))
if [ $cacheage -gt $cache_ttl ] || [ ! -s $cachedir/$cachefile ] || [ "$FORCE_REFRESH" = true ]; then
  weather_json=$(curl -s "https://en.wttr.in/$city?format=j1")
  if [[ -n "$weather_json" ]]; then
    echo $weather_json > "$cachedir/$cachefile"
  fi  
else
  weather_json=($(cat $cachedir/$cachefile))
fi

if [[ -z "$weather_json" ]]; then
  jq -n --arg text "󰖪 Off" --arg tooltip "Offline" '{text: $text, tooltip: $tooltip}'
  exit 0
fi

temp=$(echo "$weather_json" | jq -r '.current_condition[0].temp_C')
feel_temp=$(echo "$weather_json" | jq -r '.current_condition[0].FeelsLikeC')
condition_str=$(echo "$weather_json" | jq -r '.current_condition[0].weatherDesc[0].value')
humidity=$(echo "$weather_json" | jq -r '.current_condition[0].humidity')
wind=$(echo "$weather_json" | jq -r '.current_condition[0].windspeedKmph')
wind_dir=$(echo "$weather_json" | jq -r '.current_condition[0].winddir16Point')
forecast_time_utc=$(echo "$weather_json" | jq -r '.current_condition[0].observation_time')
forecast_time=$(adjust_time $forecast_time_utc $timezone)

sea_temp=$(curl -s "https://marine-api.open-meteo.com/v1/marine?latitude=41.64&longitude=41.64&current=sea_surface_temperature" | jq '.current.sea_surface_temperature')
# or tthis source sea_temp=$(curl -s "https://amindi.vip/en/batumi/" | grep -oP 'Sea temp\.\s*<span[^>]*>\K[0-9]+')
sea_text=" ${sea_temp}°C"

# Restore IFSClear
IFS=$SAVEIFS

# https://fontawesome.com/icons?s=solid&c=weather
case $(echo $condition_str | tr '[:upper:]' '[:lower:]') in
"clear" | "sunny")
    condition=""
    ;;
"partly cloudy")
    condition="󰖕"
    ;;
"cloudy")
    condition=""
    ;;
"overcast")
    condition=""
    ;;
"fog" | "freezing fog")
    condition=""
    ;;
"patchy rain possible" | "patchy light drizzle" | "light drizzle" | "patchy light rain" | "light rain" | "light rain shower" | "mist" | "rain" | "rain, mist" | "patchy rain nearby")
    condition="󰼳"
    ;;
"moderate rain at times" | "moderate rain" | "heavy rain at times" | "heavy rain" | "moderate or heavy rain shower" | "torrential rain shower" | "rain shower")
    condition=""
    ;;
"patchy snow possible" | "patchy sleet possible" | "patchy freezing drizzle possible" | "freezing drizzle" | "heavy freezing drizzle" | "light freezing rain" | "moderate or heavy freezing rain" | "light sleet" | "ice pellets" | "light sleet showers" | "moderate or heavy sleet showers")
    condition="󰼴"
    ;;
"blowing snow" | "moderate or heavy sleet" | "patchy light snow" | "light snow" | "light snow showers")
    condition="󰙿"
    ;;
"blizzard" | "patchy moderate snow" | "moderate snow" | "patchy heavy snow" | "heavy snow" | "moderate or heavy snow with thunder" | "moderate or heavy snow showers")
    condition=""
    ;;
"thundery outbreaks possible" | "patchy light rain with thunder" | "moderate or heavy rain with thunder" | "patchy light snow with thunder" | "thunderstorm in vicinity" | "rain with thunderstorm" | "thundery outbreaks in nearby" | "moderate or heavy rain in area with thunder")
    condition=""
    ;;
*)
    condition=""
    #echo -e "{\"text\":\""$condition"\", \"alt\":\""${weather[0]}"\", \"tooltip\":\""${weather[0]}: $temperature ${weather[1]}"\"}"
    ;;
esac

#echo $temp $condition

temperature="$temp($feel_temp)°C \nHumidity:$humidity% \nWind:$wind->$wind_dir"
temp_short="$temp($feel_temp)°C"

# Example logic for dynamic coloring
if [ "$temp" -le 0 ]; then
    temp_color="#7aa2f7" # Cold Blue
elif [ "$temp" -gt 25 ]; then
    temp_color="#f7768e" # Hot Red
else
    temp_color="#9ece6a" # Nice Green
fi

sea_temp_color="#7aa2f7" # Cold Bl

# if [ "$sea_temp" -le 20 ]; then
#     sea_temp_color="#7aa2f7" # Cold Blue
# elif [ "$sea_temp" -gt 28 ]; then
#     sea_temp_color="#f7768e" # Hot Red
# else
#     sea_temp_color="#9ece6a" # Nice Green
# fi

# Construct the tooltip with Pango markup
tooltip="<span color='$temp_color'>$condition_str: $temp($feel_temp)°C @ $forecast_time</span>
<span color='#e0af68'>Humidity: $humidity%</span>
<span color='#bb9af7'>Wind: $wind->$wind_dir</span>"

color_temp="<span color='$temp_color'>$condition $temp($feel_temp)°C</span> <span color='$sea_temp_color'>$sea_text</span> "

jq -n -c \
  --arg text "$color_temp" \
  --arg alt "$condition_str" \
  --arg tooltip "$tooltip" \
  '{text: $text, alt: $alt,  tooltip: $tooltip}'

#  --arg text "$temp_short $condition" \

cached_weather=" $temperature  \n$condition $condition_str\n$sea_text"

echo -e $cached_weather >  ~/.cache/.weather_cache
