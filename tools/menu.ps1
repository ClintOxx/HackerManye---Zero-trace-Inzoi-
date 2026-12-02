$s = $PSScriptRoot
$plugin = 'ZeroTrace_B5204066'

function Invoke-Tool([string]$Name, $Arguments, [int]$Max = 1200) {
    & "$s\tool.ps1" $Name ($Arguments | ConvertTo-Json -Depth 12 -Compress) $Max
}

# New rows, copied from existing entries so the animations and structure stay valid.
$rows = @(
    @{ table = 'InteractionBag'; id = 'ZT_Phone_Skim'; source = 'Self_SmartPhone_Check'; text = 'ZeroTrace: Skim funds'; talk = $false }
    @{ table = 'InteractionBag'; id = 'ZT_Phone_WipeSelf'; source = 'Self_SmartPhone_Check'; text = 'ZeroTrace: Wipe my record'; talk = $false }
    @{ table = 'InteractionBag_Talk'; id = 'ZT_Talk_Frame'; source = 'Co_Youth_Both_Break_Low_LovePoint'; text = 'ZeroTrace: Plant evidence'; talk = $true }
    @{ table = 'InteractionBag_Talk'; id = 'ZT_Talk_Messages'; source = 'Co_Youth_Both_Break_Low_LovePoint'; text = 'ZeroTrace: Plant messages'; talk = $true }
)

foreach ($row in $rows) {
    Invoke-Tool 'modkit_create_row' @{ plugin = $plugin; table = $row.table; id = $row.id; source = $row.source }
}

$entries = @()
foreach ($row in $rows) {
    $read = ((Invoke-Tool 'modkit_get_row' @{ table = $row.table; id = $row.id } 1000000 | Select-Object -Skip 1) -join "`n") | ConvertFrom-Json
    $display = $read.DisplayInfo
    $display.DisplayTextId = $row.text
    $display.DisplayCategoryTextId = ''

    $fields = [ordered]@{
        InteractionRewards             = @()
        PreferenceRewards              = @()
        InteractionBagTags             = @()
        InteractionVisibleConditionIds = @()
        InteractionEnableConditionIds  = @()
        FinishScriptIds                = @()
        DisplayInfo                    = $display
        AutonomyCooltimeMin            = 0
        AutonomySLMCooltimeMin         = 0
        AgingConditionFlags            = 480
    }
    if ($row.talk) {
        $display.PanelIconId = 'None'
        # Plain small talk instead of the break-up conversation the row was copied from.
        $sequence = @($read.InteractionSequence)
        $sequence[0].CoopId = 'Co_Store_01'
        $fields.InteractionSequence = $sequence
    }
    else {
        $fields.TPOTags = @()
        $fields.CustomTPOPlanTag = 'None'
    }
    foreach ($name in $fields.Keys) {
        $entries += @{ item = $row.id; data = $row.table; field = $name; value = $fields[$name] }
    }
}

# Append the rows to the menus that list them.
$sets = Get-Content "$s\sets.json" -Raw | ConvertFrom-Json
$selfCount = @(($sets | Where-Object id -eq 'SelfCharacter').data.SelectionSets[0].InteractionBagList).Count
$conflict = ((Invoke-Tool 'modkit_get_row' @{ table = 'TalkSelection'; id = 'Conflict' } 1000000 | Select-Object -Skip 1) -join "`n") | ConvertFrom-Json
$talkCount = @($conflict.InteractionBagList).Count
"self list: $selfCount, conflict list: $talkCount"

$selfList = @(($sets | Where-Object id -eq 'SelfCharacter').data.SelectionSets[0].InteractionBagList) + @('ZT_Phone_Skim', 'ZT_Phone_WipeSelf')
$talkList = @($conflict.InteractionBagList) + @('ZT_Talk_Frame', 'ZT_Talk_Messages')
$entries += @{ item = 'SelfCharacter'; data = 'ObjectSelectionSet'; field = 'SelectionSets[0].InteractionBagList'; value = $selfList }
$entries += @{ item = 'Conflict'; data = 'TalkSelection'; field = 'InteractionBagList'; value = $talkList }

Invoke-Tool 'modkit_set_data_batch' @{ plugin = $plugin; entries = $entries } 3000