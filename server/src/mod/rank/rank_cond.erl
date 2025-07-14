%%----------------------------------------------------
% 排行榜条件过滤
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(rank_cond).
-export([
        check/3
]).
-include("common.hrl").
-include("role.hrl").
-include("rank.hrl").
-include("partner.hrl").
-include("item.hrl").
-include("artifact.hrl").
-include("trigger.hrl").
-include("star.hrl").
-include("var.hrl").
-include("dungeon.hrl").
-include("adventure.hrl").
-include("endless.hrl").
-include("holiday.hrl").

%% @doc 条件判断
-spec check(pos_integer(), any(), any()) -> true | {true, map()} | false.
check(?rank_dungeon, #role{m_dungeon = #m_dungeon{max_dun_id = MaxDunId}}, _Data) ->
    MaxDunId >= 10100;
check(?rank_star_tower, #role{m_star_tower = #m_star_tower{max_tower = MaxTower}}, _Data) ->
    MaxTower >= 5;
check(?rank_role_power, #role{power = Power}, _Data) ->
    Power >= 10000;
check(?rank_days_partner, #role{}, #partner{power = Power}) ->
    Power >= 5000;
check(?rank_days_adventure, #role{m_adventure = #m_adventure{pass_id = PassId}}, _Data) ->
    PassId >= 1;
check(?rank_endless_round, #role{m_endless = #m_endless{max_id = MaxId}}, _Data) ->
    MaxId >= 1;
check(?rank_endless_water_round, #role{m_endless = #m_endless{new_endless_list = NewEndLessList}}, _Data) ->
    case lists:keyfind(?endless_type_water, #new_endless.type, NewEndLessList) of
        #new_endless{max_id = MaxId} when MaxId >= 1 ->
            true;
        _ ->
            false
    end;
check(?rank_endless_fire_round, #role{m_endless = #m_endless{new_endless_list = NewEndLessList}}, _Data) ->
    case lists:keyfind(?endless_type_fire, #new_endless.type, NewEndLessList) of
        #new_endless{max_id = MaxId} when MaxId >= 1 ->
            true;
        _ ->
            false
    end;
check(?rank_endless_wind_round, #role{m_endless = #m_endless{new_endless_list = NewEndLessList}}, _Data) ->
    case lists:keyfind(?endless_type_wind, #new_endless.type, NewEndLessList) of
        #new_endless{max_id = MaxId} when MaxId >= 1 ->
            true;
        _ ->
            false
    end;
check(?rank_endless_light_dark_round, #role{m_endless = #m_endless{new_endless_list = NewEndLessList}}, _Data) ->
    case lists:keyfind(?endless_type_light_dark, #new_endless.type, NewEndLessList) of
        #new_endless{max_id = MaxId} when MaxId >= 1 ->
            true;
        _ ->
            false
    end;
check(?rank_holiday_coin_rank, Role, Data) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7001_func_coin, ?hd_97001_func_coin, ?hd_997001_func_coin]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true ->
                    {true, Data};
                _ ->
                    false
            end;
        _ ->
            false
    end;
check(?rank_holiday_fast_combat_rank, Role, Data) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7002_rank_fast_combat, ?hd_97002_rank_fast_combat, ?hd_997002_rank_fast_combat]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true ->
                    {true, Data};
                _ ->
                    false
            end;
        _ ->
            false
    end;
check(?rank_holiday_shipping_rank, Role, Data) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7003_rank_shipping, ?hd_97003_rank_shipping, ?hd_997003_rank_shipping]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true ->
                    {true, Data};
                _ ->
                    false
            end;
        _ ->
            false
    end;
check(?rank_holiday_expedition_rank, Role, Data) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7004_rank_expedition, ?hd_97004_rank_expedition, ?hd_997004_rank_expedition]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true ->
                    {true, Data};
                _ ->
                    false
            end;
        _ ->
            false
    end;
check(?rank_holiday_adventure_rank, Role, Data) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7005_rank_adventure, ?hd_97005_rank_adventure, ?hd_997005_rank_adventure]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true ->
                    {true, Data};
                _ ->
                    false
            end;
        _ ->
            false
    end;
check(?rank_holiday_boss, Role, Data) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7006_func_boss, ?hd_97006_func_boss, ?hd_997006_func_boss]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?hour_s > 0 of
                true ->
                    {true, Data};
                _ ->
                    false
            end;
        _ ->
            false
    end;
check(?rank_secret_dun, Role, Data) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7009_rank_secret_dun, ?hd_97009_rank_secret_dun, ?hd_997009_rank_secret_dun]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true ->
                    {true, Data};
                _ ->
                    false
            end;
        _ ->
            false
    end;
check(?rank_hd_valentines, Role, Data) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines]) of
        #holiday{} ->
            {true, Data};
        _ ->
            false
    end;
check(_RType, #role{lev = Lev}, _Data) -> Lev >= 15;
check(_RType, _R, _Data) ->
    true.
