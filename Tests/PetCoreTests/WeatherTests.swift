import Foundation
import PetCore

func weatherTests() {
    check(Weather(code: 0, celsius: 20) == .sunny, "clear is sunny")
    check(Weather(code: 3, celsius: 13) == .cloudy, "overcast is cloudy")
    check(Weather(code: 61, celsius: 35) == .rain, "rain beats heat")
    check(Weather(code: 75, celsius: -5) == .snow, "snow beats cold")
    check(Weather(code: 95, celsius: 20) == .storm, "thunder")
    check(Weather(code: 0, celsius: 33) == .hot, "hot")
    check(Weather(code: 2, celsius: -2) == .cold, "cold")

    // Replies in the shape the service sends.
    let search = Data(#"{"results":[{"name":"London","latitude":51.50853,"longitude":-0.12574,"country":"United Kingdom"}]}"#.utf8)
    let place = Weather.place(from: search)
    check(place?.name == "London, United Kingdom", "place name")
    check(Weather.place(from: Data("{}".utf8)) == nil, "unknown city")
    let forecast = Data(#"{"current":{"time":"x","temperature_2m":13.2,"weather_code":3}}"#.utf8)
    check(Weather.current(from: forecast)?.weather == .cloudy, "forecast")
    check(Weather.current(from: Data("oops".utf8)) == nil, "bad reply")
    check(Weather.forecastURL(place!).query?.contains("latitude=51.51&longitude=-0.13") == true, "rounded")
    check(Weather.searchURL(city: "a&count=9").query?.contains("name=a%26count%3D9") == true, "city is escaped")

    for weather in Weather.allCases {
        let card = weather.badge(phase: 0)
        check(card.width == Weather.badgeWidth && card != Weather.cloudy.badge(phase: 0) || weather == .cloudy,
              "\(weather) has its own card")
    }
    check(Weather.rain.badge(phase: 0) != Weather.rain.badge(phase: 1), "rain moves")
}
