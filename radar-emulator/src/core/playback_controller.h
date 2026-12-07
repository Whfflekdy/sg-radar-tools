#pragma once

#include <common/pcr/pcr_type.h>

#include <chrono>
#include <cstddef>
#include <cstdint>
#include <optional>
#include <random>
#include <string>

class PointCloudDataset;

class PlaybackController
{
public:
	enum class LoopMode
	{
		RandomRestart,
		RestartFromBeginning,
		RestartFromActivationStart,
		StopAtEnd, // ElevSafe: 끝까지 한 번만 재생하고 멈춤 (시간이 뒤로 튀지 않게)
	};

	struct Output
	{
		pcr::Frame frame;
		std::string recordName;
		std::size_t logicalFrameIndex = 0;
		std::size_t totalFrames = 0;
		std::uint32_t streamFrameCount = 0;
		bool valid = false;
	};

	PlaybackController();

	void setDataset(const PointCloudDataset* dataset);

	void setDefaultRecordName(std::string name);
	const std::string& getDefaultRecordName() const;

	void setHeldRecordName(std::optional<std::string> name);
	const std::optional<std::string>& getHeldRecordName() const;

	void setFps(float fps);
	float getFps() const;

	void setLoopMode(LoopMode loop_mode);
	LoopMode getLoopMode() const;

	void reset();
	void restartFromBeginning(); // ElevSafe: 현재 녹화를 0번 프레임부터 다시
	bool popDueFrame(Output& out_output);

	const Output& getLastOutput() const;
	bool hasActiveRecord() const;
	std::string getActiveRecordName() const;
	std::size_t getActiveFrameIndex() const;
	std::size_t getActiveTotalFrames() const;

private:
	std::string resolveDesiredRecordName() const;
	bool reconcileActiveRecord();
	bool tryAdvanceClock();
	void activateRecord(std::string name, std::size_t total_frames);
	std::size_t chooseRandomIndex(std::size_t total_frames);
	std::size_t chooseLoopIndex(std::size_t total_frames);

	const PointCloudDataset* m_dataset = nullptr;

	std::string m_defaultRecordName;
	std::optional<std::string> m_heldRecordName;
	std::string m_activeRecordName;

	std::size_t m_nextFrameIndex = 0;
	std::size_t m_activationStartIndex = 0;
	std::uint32_t m_streamFrameCount = 0;

	float m_fps = 20.0f;
	LoopMode m_loopMode = LoopMode::StopAtEnd; // ElevSafe: 기본값을 한 번 재생으로
	bool m_finished = false;
	bool m_forceEmit = true;
	bool m_hasEmissionClock = false;
	std::chrono::steady_clock::time_point m_lastEmitTime;

	Output m_lastOutput;
	std::mt19937 m_rng;
};
