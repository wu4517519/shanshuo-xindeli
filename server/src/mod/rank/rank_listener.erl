%%----------------------------------------------------
%  排行榜监听
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(rank_listener).
-export([
    login/1
    ,rank_check/1
    ,fire/2
    ,handle/3
    ,exit_rank/2
    ,update_val/3
]).
-include("common.hrl").
-include("role.hrl").
-include("rank.hrl").
-include("trigger.hrl").
-include("partner.hrl").
-include("item.hrl").
-include("var.hrl").

%% @doc 角色登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(_Role) ->
    put(rank_check_idx, 0),
    role:set_ms_timer(rank_timer, util:rand(30000, 90000), {?MODULE, rank_check, []}),
    %% handle(power, Role, 1),
    ok.

%% @doc 定时上榜处理
-spec rank_check(#role{}) -> ok | {ok, #role{}}.
rank_check(Role) ->
    role:set_ms_timer(rank_timer, 200000, {?MODULE, rank_check, []}),
    Idx = put(rank_check_idx, get(rank_check_idx) + 1),
    do_rank_check(Role, Idx, Idx rem 2 + 1),
    ok.
do_rank_check(Role, 0, _Idx) -> %% 上线时触发一次
    do_handle([], Role, 1),
    handle(power, Role, 1),
    handle(partner_power, Role, 1),
    handle(hallows, Role, 1),
    days_rank_check(Role);
do_rank_check(Role, _, _Idx) ->
    handle(partner_power, Role, 1),
    days_rank_check(Role),
    ok.

days_rank_check(Role) ->
    handle(days_star, Role, 1),
    Count = var:get_var(Role, acc, ?var_adventure_room, 0),
    handle(days_adventure, Role, #{count => Count}),
    ok.

%% @doc 角色事件处理
-spec fire(Evt::any(), #role{}) -> ok.
fire(#evt_levup{}, Role) -> do_handle(?rank_role_lev, Role, 1);
fire(#evt_stone_all_lv{}, Role) ->
    do_handle(?rank_gemstone_power, Role, 1),
    do_handle(?rank_gemstone, Role, 1);
fire(_Evt, _Role) -> ok.

%% @doc 上榜处理
-spec handle(atom(), any(), any()) -> ok.
handle(power, R, Data) ->
    put(rank_partner_power, ?true),
    do_handle(?rank_role_power, R, Data);
handle(partner_power, R, _Data) ->
    case erase(rank_partner_power) of
        ?true -> %% 有变化才需要处理上榜
            RType = ?rank_days_partner,
            case days_rank_mgr:check_open_type([RType]) of
                 [_ | _] ->
                    #rank_cfg{min_val = MinVal} = rank_zone:cfg(RType),
                    L = rank:get_partners_in_rank(R, MinVal),
                    lists:foldl(fun(P, N) -> do_handle(RType, R, P), N + 1 end, 1, L);
                _ -> skip
            end;
        _ -> skip
    end;
handle(dungeon, Role = #role{}, Data) ->
    do_handle(?rank_dungeon, Role, Data);
handle(star_tower, Role = #role{}, Data) ->
    do_handle(?rank_star_tower, Role, Data);
handle(days_adventure,  Role = #role{}, Data) ->
    do_handle(?rank_days_adventure, Role, Data);
handle(endless_round,  Role = #role{}, Data) ->
    do_handle(?rank_endless_round, Role, Data);
handle(endless_water_round,  Role = #role{}, Data) ->
    do_handle(?rank_endless_water_round, Role, Data);
handle(endless_fire_round,  Role = #role{}, Data) ->
    do_handle(?rank_endless_fire_round, Role, Data);
handle(endless_wind_round,  Role = #role{}, Data) ->
    do_handle(?rank_endless_wind_round, Role, Data);
handle(endless_light_dark_round,  Role = #role{}, Data) ->
    do_handle(?rank_endless_light_dark_round, Role, Data);
handle(loss_gold, Role = #role{}, Data) ->
    do_handle(?rank_loss_gold, Role, Data);
handle(recruit, Role = #role{}, Data) ->
    do_handle(?rank_recruit, Role, Data);
handle(divination, Role = #role{}, Data) ->
    do_handle(?rank_divination, Role, Data);
handle(feat_point, Role = #role{}, Data) ->
    do_handle(?rank_feat_point, Role, Data);
handle(treasure, Role = #role{}, Data) ->
    do_handle(?rank_days_treasure, Role, Data);
handle(convert, Role = #role{}, Data) ->
    do_handle(?rank_holiday_coin_rank, Role, Data);
handle(adventure, Role, Data) ->
    do_handle(?rank_adventure, Role, Data);
handle(shipping, Role = #role{}, Data) ->
    do_handle(?rank_holiday_shipping_rank, Role, Data);
handle(expedition, Role = #role{}, Data) ->
    do_handle(?rank_holiday_expedition_rank, Role, Data);
handle(holiday_boss, Role = #role{}, Data) ->
    do_handle(?rank_holiday_boss, Role, Data);
handle(fast_combat, Role = #role{}, Data) ->
    do_handle(?rank_holiday_fast_combat_rank, Role, Data);
handle(element_temple, Role = #role{}, Data) ->
    do_handle(?rank_element_temple, Role, Data);
handle(adventure_holiday, Role = #role{}, Data) ->
    do_handle(?rank_holiday_adventure_rank, Role, Data);
handle(dungeon_heaven, Role = #role{}, Data) ->
    do_handle(?rank_dungeon_heaven, Role, Data);
handle(secret_dun, Role = #role{}, Data) ->
    do_handle(?rank_secret_dun, Role, Data);
handle(valentines_score, Role = #role{}, Data) ->
    do_handle(?rank_hd_valentines, Role, Data);
handle(_Label, _R, _Data) ->
    ok.

%%----------------------------------
%% 内部方法
%%----------------------------------

%% 执行
do_handle(RTypeList, Role, Args) ->
    do_handle(RTypeList, Role, Args, #rank_rc.val1).
do_handle([], _Role, _Args, _ValPos) ->
    ok;
do_handle([RType | T], Role, Args, ValPos) ->
    do_handle(RType, Role, Args, ValPos),
    do_handle(T, Role, Args, ValPos);
do_handle(RType, Role, Args, ValPos) ->
    CheckRtn = case rank_cond:check(RType, Role, Args) of
                   true ->  {true, Args};
                   {true, RtnArgs} -> {true, RtnArgs};
                   False -> False
               end,
    case CheckRtn of
        {true, NArgs} ->
            case rank_convert:do(RType, Role, NArgs) of
                {ok,  RankRcs = [_ | _]} ->
                    [in_rank(RType, element(ValPos, RankRc), RankRc) ||   RankRc <- RankRcs];
                {ok, RankRc} when is_record(RankRc, rank_rc) ->
                    Value = element(ValPos, RankRc),
                    in_rank(RType, Value, RankRc);
                _ ->
                    skip
            end;
        _ -> skip
    end,
    ok.

%% 上榜
in_rank(Type, Value, RankRc) ->
    ?DEBUG("rank listen in rank ~w, ~w",[Type, Value]),
    #rank_cfg{exit_rank = ExitRank, num = _Max, min_val = MinVal} = rank_zone:cfg(Type),
    case Value >= MinVal of
        true ->
            Id = element(?rank_rc_key, RankRc),
            in_rank(Type, Id, Value, RankRc);
        false when ExitRank =:= ?true ->
            exit_rank(Type, element(?rank_rc_key, RankRc));
        _ ->
            ok
    end.

%% 下榜
exit_rank(Type, Id) ->
    rank_zone:cast(Type, {exit_rank, Type, Id}).

in_rank(Type, Id, Value, RankRc) ->
    rank_zone:cast(Type, {in_rank, Type, Id, Value, RankRc}).

%% 更换头像后更新排行数据
update_val(repair, _, _) ->
    [rank_zone:cast(Type, {repair, Type}) || Type <- ?rank_update_val_types],
    ok;
update_val(face, Id, {FaceId, FaceUpdateTime, FaceFile}) when is_integer(FaceUpdateTime) ->
    KVList = [
        {#rank_rc.face_id, FaceId}
        ,{#rank_rc.face_update_time, FaceUpdateTime}
        ,{#rank_rc.face_file, FaceFile}
    ],
    [rank_zone:cast(Type, {update_val, Type, Id, KVList}) || Type <- ?rank_update_val_types],
    ok;
update_val(avatar, Id, Val) ->
    [rank_zone:cast(Type, {update_val, Type, Id, #rank_rc.avatar_bid, Val}) || Type <- ?rank_update_val_types],
    ok;
update_val(name, Id, Val) ->
    [rank_zone:cast(Type, {update_val, Type, Id, #rank_rc.name, Val}) || Type <- ?rank_update_val_types],
    ok;
update_val(look_id, Id, Val) ->
    [rank_zone:cast(Type, {update_val, Type, Id, #rank_rc.look_id, Val}) || Type <- ?rank_update_val_types],
    ok;
update_val(_, _, _) ->
    skip.
