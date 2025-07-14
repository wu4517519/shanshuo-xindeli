%%----------------------------------------------------
%  排行榜数据转换
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(rank_convert).
-export([
    do/3
]).
-include("common.hrl").
-include("role.hrl").
-include("rank.hrl").
-include("assets.hrl").
-include("guild.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("var.hrl").
-include("item.hrl").
-include("avatar.hrl").
-include("dungeon.hrl").
-include("star.hrl").
-include("endless.hrl").
-include("hallows.hrl").
-include("dial.hrl").
-include("adventure.hrl").
-include("element_temple.hrl").
-include("looks.hrl").

%% @doc 数据转换
-spec do(RType::non_neg_integer(), Data::tuple(), ExtData::any()) -> {ok, tuple()} | error.
do(RType, Role = #role{id = {Rid, SrvId}, name = Name, sex = Sex, lev = Lev, face_id = FaceId, power = Power, guild_bag = #guild_bag{name = GuildName}, m_avatar = #m_avatar{used = AvatarBaseId}, m_look = #m_look{use_id = LookId}}, Data) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    RankRc = #rank_rc{id = {Rid, SrvId}, rid = Rid, srv_id = SrvId, name = Name, look_id = LookId, sex = Sex, lev = Lev, face_id = FaceId, guild_name = GuildName, power = Power, time = date:unixtime(), avatar_bid = AvatarBaseId, face_update_time = FaceUpdateTime, face_file = FaceFile},
    do_do(RType, Role, Data, RankRc);
do(RType, Role, Data) ->
    do_do(RType, Role, Data, #rank_rc{time = date:unixtime()}).

%% @doc 等级排行榜
do_do(?rank_role_lev, #role{lev = Lev, uplev_time = UpLevTime}, _Data, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Lev, val2 = UpLevTime}};

%% @doc 战力排行榜
do_do(?rank_role_power, _Role = #role{power = Power, lev = Lev}, _Data, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Power, val2 = Lev}};

%% @doc 冒险进度排行榜
do_do(?rank_dungeon, _Role = #role{m_dungeon = #m_dungeon{max_dun_id = MaxDunId}}, _Data, RankRc) ->
    {ok, RankRc#rank_rc{val1 = MaxDunId}};

%% @doc 星命塔排行榜
do_do(?rank_star_tower, _Role = #role{m_star_tower = #m_star_tower{max_tower = MaxTower}}, #{time := Time}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = MaxTower, val2 = Time}};

%% @doc 点金排行榜
do_do(?rank_holiday_coin_rank, _Role, #{count := Count, time := Time}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Count, val2 = Time}};

%% @doc 远征排行榜
do_do(?rank_holiday_expedition_rank, _Role, #{count := Count, time := Time}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Count, val2 = Time}};

%% @doc 位面谜踪排行榜
do_do(?rank_secret_dun, _Role, #{count := Count, time := Time}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Count, val2 = Time}};

%% @doc 情人节大作战排行榜
do_do(?rank_hd_valentines, _Role, #{count := Count, time := Time, power := Power}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Count, val2 = Time, val3 = Power}};

%% @doc 活动boss排行榜
do_do(?rank_holiday_boss, _Role, #{score := Score, time := Time, power := Power}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Score, val2 = Time, val3 = Power}};

%% @doc 远航排行榜
do_do(?rank_holiday_shipping_rank, _Role, #{count := Count, time := Time}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Count, val2 = Time}};

%% @doc 快速作战排行榜
do_do(?rank_holiday_fast_combat_rank, _Role, #{count := Count, time := Time}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Count, val2 = Time}};

%% @doc 冒险排行榜
do_do(?rank_holiday_adventure_rank, _Role, #{count := Id, num := Num}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Id, val2 = Num}};

%% @doc 神装副本排行榜
do_do(?rank_dungeon_heaven, _Role, #{star := Star, time := Time}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Star, val2 = Time}};

%% 英雄战力排行榜
do_do(?rank_partner_power, #role{}, #partner{power = Power, lev = Lev, bid = Bid, quality = Quality, star = Star}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Power, val2 = Quality, val3 = Star, ext = [{partner, Bid, Lev}]}};

%% 七天英雄排行
do_do(?rank_days_partner, #role{}, Partner = #partner{power = Power,  quality = Quality, star = Star}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Power, val2 = Quality, val3 = Star, ext = Partner}};

%% 七天神界冒险排行榜
do_do(?rank_days_adventure, #role{}, #{count := Count}, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Count}};

%% 无尽试炼通关数
do_do(?rank_endless_round, #role{m_endless = #m_endless{max_id = MaxId}, power = Power}, _Data, RankRc) ->
    {ok, RankRc#rank_rc{val1 = MaxId, val2 = Power}};

%% 无尽试炼水类型通关数
do_do(?rank_endless_water_round, Role = #role{m_endless = #m_endless{new_endless_list = NewEndLessList}, power = Power}, _Data, RankRc) ->
    case lists:keyfind(?endless_type_water, #new_endless.type, NewEndLessList) of
        #new_endless{max_id = MaxId} ->
            {ok, RankRc#rank_rc{val1 = MaxId, val2 = Power}};
        _ ->
            ?ERR("无尽试炼上榜出错~ts id:~w, 类型~w, 无尽列表~w",[Role#role.name, Role#role.id, ?endless_type_water, NewEndLessList]),
            error
    end;

%% 无尽试炼火类型通关数
do_do(?rank_endless_fire_round, Role = #role{m_endless = #m_endless{new_endless_list = NewEndLessList}, power = Power}, _Data, RankRc) ->
    case lists:keyfind(?endless_type_fire, #new_endless.type, NewEndLessList) of
        #new_endless{max_id = MaxId} ->
            {ok, RankRc#rank_rc{val1 = MaxId, val2 = Power}};
        _ ->
            ?ERR("无尽试炼上榜出错~ts id:~w, 类型~w, 无尽列表~w",[Role#role.name, Role#role.id, ?endless_type_fire, NewEndLessList]),
            error
    end;

%% 无尽试炼风类型通关数
do_do(?rank_endless_wind_round, Role = #role{m_endless = #m_endless{new_endless_list = NewEndLessList}, power = Power}, _Data, RankRc) ->
    case lists:keyfind(?endless_type_wind, #new_endless.type, NewEndLessList) of
        #new_endless{max_id = MaxId} ->
            {ok, RankRc#rank_rc{val1 = MaxId, val2 = Power}};
        _ ->
            ?ERR("无尽试炼上榜出错~ts id:~w, 类型~w, 无尽列表~w",[Role#role.name, Role#role.id, ?endless_type_wind, NewEndLessList]),
            error
    end;

%% 无尽试炼光暗类型通关数
do_do(?rank_endless_light_dark_round, Role = #role{m_endless = #m_endless{new_endless_list = NewEndLessList}, power = Power}, _Data, RankRc) ->
    case lists:keyfind(?endless_type_light_dark, #new_endless.type, NewEndLessList) of
        #new_endless{max_id = MaxId} ->
            {ok, RankRc#rank_rc{val1 = MaxId, val2 = Power}};
        _ ->
            ?ERR("无尽试炼上榜出错~ts id:~w, 类型~w, 无尽列表~w",[Role#role.name, Role#role.id, ?endless_type_light_dark, NewEndLessList]),
            error
    end;

%% 钻石消耗榜
do_do(?rank_loss_gold, Role, _Data, RankRc) ->
    Count = var:get_var(Role, other, ?var_other_cluster_loss_gold, 0),
    {ok, RankRc#rank_rc{val1 = Count}};

%% 召唤次数榜
do_do(?rank_recruit, Role, _Data, RankRc) ->
    Count = var:get_var(Role, other, ?var_other_cluster_recruit, 0),
    {ok, RankRc#rank_rc{val1 = Count}};

%% 观星次数榜
do_do(?rank_divination, Role, _Data, RankRc) ->
    Count = var:get_var(Role, other, ?var_other_cluster_divination, 0),
    {ok, RankRc#rank_rc{val1 = Count}};

%% 寻宝次数
do_do(?rank_days_treasure, #role{m_dial = #m_dial{info = Info}}, _Data, RankRc) ->
    Count = lists:sum([N||#dial_info{count = N}<- Info]),
    {ok, RankRc#rank_rc{val1 = Count}};

%% 成就排行榜
do_do(?rank_feat_point, Role = #role{}, _Data, RankRc) ->
    FeatPoint = var:get_var(Role, acc, ?var_feat_point, 0),
    {ok, RankRc#rank_rc{val1 = FeatPoint }};

%% 冒险排行榜
do_do(?rank_adventure, #role{m_adventure = #m_adventure{id = Id, explore_num = Num}}, _Data, RankRc) ->
    {ok, RankRc#rank_rc{val1 = Id, val2 = Num}};

%% 元素神殿
do_do(?rank_element_temple, #role{m_element_temple = #m_element_temple{combat_list = List}, power = Power}, _Data, RankRc) ->
    PassDun = lists:sum([Num || {_, Num} <- List]),
    {ok, RankRc#rank_rc{val1 = PassDun, val2 = Power}};

do_do(_RType, _Role, _Data, _RankRc) -> %% 容错
    error.
