#pragma once
#include "Commandlets/Commandlet.h"
#include "FeiXuePSOCommandlet.generated.h"
UCLASS()
class UFeiXuePSOCommandlet : public UCommandlet
{
    GENERATED_BODY()
public:
    virtual int32 Main(const FString& Params) override;
};