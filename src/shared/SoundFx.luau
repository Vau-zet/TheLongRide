--!strict
-- Kurze 3D-Geräusche an einem Teil abspielen. Vom Server aus hören es alle,
-- vom Client aus nur der eigene Spieler.

local Debris = game:GetService("Debris")

local SoundFx = {}

function SoundFx.play(parent: Instance, soundId: string, volume: number?, speed: number?, maxSeconds: number?)
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume or 0.8
	s.PlaybackSpeed = speed or 1
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = 70
	s.Parent = parent
	s:Play()
	Debris:AddItem(s, maxSeconds or 8)
	return s
end

return SoundFx
