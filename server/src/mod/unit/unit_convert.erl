%%----------------------------------------------------
%% 单位信息转换
%%
%% @author wpf(wprehard@qq.com)
%% @end
%%----------------------------------------------------

-module(unit_convert).
-export([
        to/2
    ]).

-include("common.hrl").
-include("unit.hrl").
-include("attr.hrl").
-include("pos.hrl").
-include("combat.hrl").
-include("role.hrl").

%% @doc 将#unit{}转换成其它数据格式
-spec to(Mode, Unit) -> {ok, tuple()} | {error, {unit_convert_failure, atom()}} when
    Mode :: atom() | tuple(),
    Unit :: pos_integer() | #unit_data{} | #unit{}.
%% base数据转为单位数据
to(unit, UnitBaseId) ->
    case unit_data:get(UnitBaseId) of
        UnitData = #unit_data{} ->
            to({unit, {0, 0, 0}, #{}}, UnitData);
        _ ->
            {error, {unit_convert_failure, to_unit}}
    end;
to({unit, Pos, Args}, UnitBaseId) when is_integer(UnitBaseId) ->
    case unit_data:get(UnitBaseId) of
        UnitData = #unit_data{} ->
            to({unit, Pos, Args}, UnitData);
        _ ->
            {error, {unit_convert_failure, to_unit}}
    end;

to({unit, {MapId, X, Y}, Args}, #unit_data{bid = BaseId, type = Type, status = Status, nature = Nature, name = Name, speed = Speed, t_move = Tmove, t_atk = Tatk, looks = Looks, lock = Lock, lev = Lev, career = Career, sex = Sex, def_status = DefStatus, activity = Activity, guide_lev = GuideLev, minor_type = MinorType}) ->
    Evt = maps:get(evts, Args, []),
    Disabled = maps:get(disabled, Args, <<>>),
    Extra = maps:get(extra, Args, []),
    Pos = #pos{map_id = MapId, x = X, y = Y},
    TmoveM = case Tmove > 1 of
        true -> util:rand(Tmove * 1000, Tmove * 1000 + 1000);
        false -> util:rand(3000, 5000) %% 默认3秒
    end,
    TatkM = case Tatk > 1 of
        true -> Tatk * 1000;
        false -> 3 * 1000
    end,
    NewLooks = Looks ++ maps:get(looks, Args, []),
    {ok, #unit{base_id = BaseId, type = Type, status = Status, nature = Nature, name = util:to_binary(Name), speed = Speed, career = Career, sex = Sex, t_move = TmoveM, t_atk = TatkM, looks = NewLooks, lock = Lock, pos = Pos, evt = Evt, lev = Lev, disabled = util:to_binary(Disabled), def_status = DefStatus, activity = Activity, guide_lev = GuideLev, minor_type = MinorType, extra = Extra}};

%% 转为#map_unit{}
to(map_unit, #unit{id = Id, type = Type, status = Status, name = Name, base_id = BaseId, hp = Hp, hp_max = HpMax, speed = Speed, pos = #pos{x = X, y = Y}, looks = Looks, activity = Activity, guide_lev = GuideLev, lev = Lev, career = Career, sex = Sex}) ->
    {ok, #map_unit{id = Id, type = Type, status = Status, name = Name, base_id = BaseId, hp = Hp, hp_max = HpMax, speed = Speed, x = X, y = Y, looks = Looks, activity = Activity, guide_lev = GuideLev, lev = Lev, career = Career, sex = Sex}};

%% 无法转换
to(Type, _Data) -> ?ERR("======= ~w =~w", [Type, _Data]), {error, {unit_convert_failure, Type}}.
