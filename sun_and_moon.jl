using Pkg; Pkg.activate(".")

using AstroLib, TimeZones
using Dates, Roots, Plots

theme(:vibrant)

# Location setup: latitude, longitude in degrees
latitude = 45.7640     # Lyon
longitude = 4.8357
obs_altitude = 212
local_tz = TimeZone("Europe/Paris")

# Date range
start_date = Date(2025, 8, 4)

date_to_jd(date) = jdcnv(DateTime(date))

function get_altitude(jd, posfun=sunpos)
    sun_ra_dec = posfun(jd)
    sun_alt, sun_az, _ = eq2hor(sun_ra_dec[1], sun_ra_dec[2], jd, latitude, longitude, obs_altitude)
    sun_alt
end

## make a plot

start_date = Date(2025, 8, 8)

jd_start = date_to_jd(start_date)
jd_end   = date_to_jd(start_date + Day(1))

t = LinRange(jd_start, jd_end, 100)

p = plot(t, get_altitude.(t, sunpos), label = "Sun altitude", xlabel = "Julian time")
plot!(t, get_altitude.(t, moonpos), label = "Moon altitude", ylabel = "Altitude")
hline!([0], label = "Horizon",c="gray", dpi=150)

savefig(p, "altitudes.png")
p

##

function find_crossing(start_date, num_days, posfun)

    jd_start = date_to_jd(start_date)
    jd_end = date_to_jd(start_date + Day(num_days))

    times = LinRange(jd_start, jd_end, 24*60*num_days) # 1 minute resolution
    altitudes = get_altitude.(times, posfun)

    crossings =  @NamedTuple{time::DateTime, event::Symbol}[]

    for i in 2:length(altitudes)
        if altitudes[i-1] < 0 && altitudes[i] ≥ 0
            push!(crossings, (
                time = daycnv(times[i]),
                event = :rise,
            ))
        elseif altitudes[i-1] ≥ 0 && altitudes[i] < 0
            push!(crossings, (
                time = daycnv(times[i]),
                event = :set,
            ))
        end
    end
    crossings
end

get_event(jd, posfun, dt) = get_altitude(jd+dt, posfun) - get_altitude(jd, posfun) > 0 ? :rise : :set

## make a second plot showing crossings

start_date = Date(2025, 8, 4)

sun_crossings  = find_crossing(start_date, 1, sunpos)
moon_crossings = find_crossing(start_date, 1, moonpos)

t = [DateTime(start_date) + Minute(i) for i in 1:(24*60)]
jdt = date_to_jd.(t)

p = plot(t, get_altitude.(jdt, sunpos), label = "Sun altitude", xlabel = "Julian time", ylabel = "Altitude")
plot!(t, get_altitude.(jdt, moonpos), label = "Moon altitude", xrotation = 45, dpi = 150)
hline!([0], label = "Horizon",c="gray")
scatter!(getfield.(sun_crossings, :time), zeros(2), c="orange", label = "")
scatter!(getfield.(moon_crossings, :time), zeros(2), c="blue", label = "")

savefig(p, "altitudes_crossings.png")
p

## compute crossing for the next years or so

d = 360

sun_crossings = find_crossing(start_date, d, sunpos)

moon_crossings = find_crossing(start_date, d, moonpos)

## find crossing that coincides within 30 minute window

T = @NamedTuple{time::DateTime, event::Symbol}
coincidences = Tuple{T,T}[]

for s in sun_crossings
    for m in moon_crossings
        if abs(s.time - m.time) < Minute(30)
            push!(coincidences, (s,m))
        end
    end
end

for c in coincidences
    date = Dates.format(c[1].time, "d u, Y") 
    suntime = ZonedDateTime(c[1].time, local_tz; from_utc=true)
    suntime = Dates.format(suntime, "HHhMM")
    
    moontime = ZonedDateTime(c[2].time, local_tz; from_utc=true)
    moontime = Dates.format(moontime, "HHhMM")

    moon_phase = mphase(date_to_jd(c[2].time))
    moon_phase = round(100*moon_phase, digits=1)

    println("On the $date, sun$(c[1].event) at $(suntime), moon$(c[2].event) at $(moontime) (phase=$(moon_phase)%)")
end

## export to md

open("coincidences.md", "w") do io
    write(io, "<div style=\"overflow-x:auto;\">\n\n")
    write(io, "| Date       | Sun Event | Sun Time | Moon Event | Moon Time | Moon Phase (%) |\n")
    write(io, "|------------|-----------|----------|------------|-----------|----------------|\n")

    for c in coincidences
        date_str = Dates.format(c[1].time, "d u, Y") 

        suntime = ZonedDateTime(c[1].time, local_tz; from_utc=true)
        suntime_str = Dates.format(suntime, "HHhMM")
        
        moontime = ZonedDateTime(c[2].time, local_tz; from_utc=true)
        moontime_str = Dates.format(moontime, "HHhMM")

        moon_phase = mphase(date_to_jd(c[2].time))
        moon_phase = round(100*moon_phase, digits=1)

        write(io, "| $(date_str) | sun$(c[1].event) | $(suntime_str) | moon$(c[2].event) | $(moontime_str) | $(moon_phase) |\n")
    end

    write(io, "\n</div>\n")
end

## make a plot of crossings

plot([to_local_dt(s.time) for s in sun_crossings if s.event == :rise])
plot!([to_local_dt(s.time) for s in sun_crossings if s.event == :set])

plot!([to_local_dt(s.time) for s in moon_crossings if s.event == :rise])
plot!([to_local_dt(s.time) for s in moon_crossings if s.event == :set])


##
