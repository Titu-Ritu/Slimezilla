-- Format — friendly number text for kids: $1.2K, $34M, Size 12.5

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

function Format.Short(n: number): string
	n = math.max(0, n)
	if n < 1000 then
		return tostring(math.floor(n))
	end
	local i = 1
	while n >= 1000 and i < #SUFFIXES do
		n /= 1000
		i += 1
	end
	local text
	if n >= 100 then
		text = string.format("%d", math.floor(n))
	elseif n >= 10 then
		text = string.format("%.1f", math.floor(n * 10) / 10)
	else
		text = string.format("%.2f", math.floor(n * 100) / 100)
	end
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "%.?0+$", "") -- 1.50K -> 1.5K, 2.00K -> 2K (but 700K stays 700K)
	end
	return text .. SUFFIXES[i]
end

function Format.Money(n: number): string
	return "$" .. Format.Short(n)
end

function Format.Size(n: number): string
	if n >= 1000 then
		return Format.Short(n)
	end
	return string.format("%.1f", n)
end

return Format
