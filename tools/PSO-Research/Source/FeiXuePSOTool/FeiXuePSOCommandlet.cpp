#include "FeiXuePSOCommandlet.h"
#include "PipelineFileCache.h"
#include "Misc/FileHelper.h"
#include "Misc/Parse.h"
#include "HAL/FileManager.h"
int32 UFeiXuePSOCommandlet::Main(const FString& Params)
{
    FString Input, HashFile, Output;
    if (!FParse::Value(*Params,TEXT("Input="),Input) || !FParse::Value(*Params,TEXT("Hashes="),HashFile) || !FParse::Value(*Params,TEXT("Output="),Output)) return 1;
    TArray<FString> Lines;
    if (!FFileHelper::LoadFileToStringArray(Lines,*HashFile)) return 2;
    TSet<FString> Hashes;
    for (FString Line : Lines) { Line.TrimStartAndEndInline(); if (Line.Len()==40) Hashes.Add(Line.ToUpper()); }
    if (Hashes.Num()!=193) return 3;
    TUniquePtr<FArchive> Reader(IFileManager::Get().CreateFileReader(*Input));
    if (!Reader || Reader->TotalSize()<17) return 4;
    uint64 Magic=0; uint32 Version=0, GameVersion=0; uint8 Platform=0;
    *Reader << Magic << Version << GameVersion << Platform;
    Reader.Reset();
    TSet<FPipelineCacheFileFormatPSO> All, Selected;
    if (!FPipelineFileCacheManager::LoadPipelineFileCacheInto(Input,All)) return 5;
    auto Hit = [&Hashes](const FSHAHash& Hash) { return Hashes.Contains(Hash.ToString().ToUpper()); };
    for (const FPipelineCacheFileFormatPSO& P : All)
    {
        bool Match=false;
        switch(P.Type)
        {
        case FPipelineCacheFileFormatPSO::DescriptorType::Compute: Match=Hit(P.ComputeDesc.ComputeShader); break;
        case FPipelineCacheFileFormatPSO::DescriptorType::Graphics: Match=Hit(P.GraphicsDesc.VertexShader)||Hit(P.GraphicsDesc.FragmentShader)||Hit(P.GraphicsDesc.GeometryShader)||Hit(P.GraphicsDesc.MeshShader)||Hit(P.GraphicsDesc.AmplificationShader); break;
        case FPipelineCacheFileFormatPSO::DescriptorType::RayTracing: Match=Hit(P.RayTracingDesc.ShaderHash); break;
        default: return 6;
        }
        if (Match) Selected.Add(P);
    }
    UE_LOG(LogTemp,Display,TEXT("PSO SUMMARY: Version=%u GameVersion=%u Platform=%u Total=%d Selected=%d"),Version,GameVersion,(uint32)Platform,All.Num(),Selected.Num());
    if (Selected.Num()!=140) return 7;
    if (!FPipelineFileCacheManager::SavePipelineFileCacheFrom(GameVersion,(EShaderPlatform)Platform,Output,Selected)) return 8;
    TSet<FPipelineCacheFileFormatPSO> Verified;
    if (!FPipelineFileCacheManager::LoadPipelineFileCacheInto(Output,Verified)||Verified.Num()!=Selected.Num()) return 9;
    for (const FPipelineCacheFileFormatPSO& P : Selected) if (!Verified.Contains(P)) return 10;
    UE_LOG(LogTemp,Display,TEXT("FEIXUE PSO CACHE VERIFIED: %d PSOs"),Verified.Num());
    return 0;
}