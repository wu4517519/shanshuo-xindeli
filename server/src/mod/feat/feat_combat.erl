%%----------------------------------------------------
%% 处理战斗相关的成就
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(feat_combat).
-export([
    combat_over_fire/4
    ,combat_over_fire_pk/4
]).
-include("common.hrl").
-include("role.hrl").
-include("combat.hrl").
-include("trigger.hrl").

%% @doc 战斗结算后回调
-spec combat_over_fire(#role{}, a | b, #combat{}, #combat_result{}) -> #role{}.
combat_over_fire(Role, AOrB,
    #combat{type = CombatType, round = Round},
    CombatResult = #combat_result{
        result = ResultT,
        a_stat_info = AStatInfo,
        b_stat_info = BStatInfo,
        is_balance = IsBalance
    }) ->
    HpInfo = case AOrB of
                 a -> [{Pos, Hp, HpMax} || #{pos := Pos, hp := Hp, hp_max := HpMax} <- AStatInfo];
                 _ -> [{Pos, Hp, HpMax} || #{pos := Pos, hp := Hp, hp_max := HpMax} <- BStatInfo]
             end,
    Power1 = lists:sum([Power || #{power := Power} <- AStatInfo]),
    Power2 = lists:sum([Power || #{power := Power} <- BStatInfo]),
    {APower, BPower} = util:if_true(AOrB == a, {Power1, Power2}, {Power2, Power1}),
    Result = util:if_true(AOrB == a, ResultT, util:if_true(ResultT == ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE, ?COMBAT_RESULT_WIN)),
    HaloDizzyNum = util:if_true(AOrB == a, CombatResult#combat_result.a_halo_dizzy_num, CombatResult#combat_result.b_halo_dizzy_num),
    MaxNumDiff = util:if_true(AOrB == a, CombatResult#combat_result.a_max_num_def, CombatResult#combat_result.b_max_num_def),
    KillInfo = util:if_true(AOrB == a, CombatResult#combat_result.a_kill_info, CombatResult#combat_result.b_kill_info),
    DizzyInfo = util:if_true(AOrB == a, CombatResult#combat_result.a_control_info, CombatResult#combat_result.b_control_info),
    HurtStatistics = util:if_true(AOrB == a, CombatResult#combat_result.hurt_statistics_a, CombatResult#combat_result.hurt_statistics_b),
    CurtStatistics = util:if_true(AOrB == a, CombatResult#combat_result.curt_statistics_a, CombatResult#combat_result.curt_statistics_b),
    ContinueHurt = util:if_true(AOrB == a, CombatResult#combat_result.a_continue_hurt, CombatResult#combat_result.b_continue_hurt),
    AntiKillCount = util:if_true(AOrB == a, CombatResult#combat_result.a_anti_kill_count, CombatResult#combat_result.b_anti_kill_count),
    HaloKillCount = util:if_true(AOrB == a, CombatResult#combat_result.a_halo_kill_count, CombatResult#combat_result.b_halo_kill_count),
    ReviveInfo = util:if_true(AOrB == a, CombatResult#combat_result.a_revive_info, CombatResult#combat_result.b_revive_info),
    FireBuffNum = util:if_true(AOrB == a, CombatResult#combat_result.a_fire_buff_num, CombatResult#combat_result.b_fire_buff_num),
    DodgeCount = util:if_true(AOrB == a, CombatResult#combat_result.a_dodge_count, CombatResult#combat_result.b_dodge_count),
    ASpriteKillNum = util:if_true(AOrB == a, CombatResult#combat_result.a_sprite_kill_count, 0),

    Evts = util:if_true(IsBalance == ?true, [#evt_combat_balance{}], []),
    Evts_1 =
    case lists:member(CombatType, ?COMBAT_ALL_PVP_TYPE) of
        true ->
            EvtT = #evt_combat_pvp_over{
                round = Round,
                atk_power = APower,
                def_power = BPower,
                result = Result,
                halo_dizzy_num = HaloDizzyNum,
                hp_info = HpInfo,
                max_num_diff = MaxNumDiff,
                kill_info = KillInfo,
                dizzy_info = DizzyInfo
            },
            [EvtT | Evts];
        _ -> Evts
    end,
    CombatOverEvt = #evt_combat_over{
        hurt_statistics_a = HurtStatistics
        ,curt_statistics_a = CurtStatistics
        ,combat_type = CombatType
        ,continue_hurt = ContinueHurt
        ,anti_kill_num = AntiKillCount
        ,halo_kill_num = HaloKillCount

        ,revive_info = ReviveInfo
        ,max_fire_num = FireBuffNum
        ,dodge_count = DodgeCount
        ,sprite_kill_num = ASpriteKillNum
    },
    ?DEBUG("[~ts]AOrB:~w, HurtStatistics:~w", [Role#role.name, AOrB, HurtStatistics]),
    role_trigger:fire([CombatOverEvt | Evts_1], Role).
combat_over_fire_pk(Role, AOrB,
    #combat{type = CombatType},
    CombatResult) ->
    ASpriteKillNum = util:if_true(AOrB == a, CombatResult#combat_result.a_sprite_kill_count, 0),
    CombatOverEvt = #evt_combat_over{
        combat_type = CombatType
        ,sprite_kill_num = ASpriteKillNum
    },
    role_trigger:fire([CombatOverEvt], Role).