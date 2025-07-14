%% ---------------------------------------
%% 日志模块
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(log).
-export([
    buff_start/0,
    buff_clean/0,
    buff_clean_all/0,
    buff_commit/0,
    show_buff/0,
    save/2,
    log_gain/5,
    log_assets/5,
    gain_item/3,
    gain_item/4,
    loss_item/3,
    loss_item/4,
    apply_log/2,
    chat/5
]
).

-define(app_key, '@log_write_buffs').

-include("common.hrl").
-include("role.hrl").
-include("login.hrl").
-include("log.hrl").
-include("link.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("say.hrl").
-include("partner.hrl").
-include("mail.hrl").
-include("item.hrl").
-include("quest.hrl").
-include("rank.hrl").
-include("attr.hrl").
-include("var.hrl").
-include("endless.hrl").
-include("star.hrl").
-include("dungeon.hrl").

%% @doc #gain{} | #loss{}日志处理
log_gain([I | T], OldRole, NewRole, Type, Msg) ->
    log_gain(I, OldRole, NewRole, Type, Msg),
    T1 = del_same_gain(I, T),
    log_gain(T1, OldRole, NewRole, Type, Msg);
log_gain(G = #gain{val = Val}, OldRole, NewRole, Type, Msg) when is_integer(Val) ->
    log_assets(G, OldRole, NewRole, Type, Msg);
log_gain(G = #loss{val = Val}, OldRole, NewRole, Type, Msg) when is_integer(Val) ->
    log_assets(G, OldRole, NewRole, Type, Msg);
log_gain(G = #gain{}, OldRole, NewRole, Type, Msg) ->
    gain_item(G, OldRole, NewRole, Type, Msg);
log_gain(G = #loss{}, OldRole, NewRole, Type, Msg) ->
    loss_item(G, OldRole, NewRole, Type, Msg);
log_gain(#gain_loss_opts{return_gl = NewGL}, OldRole, NewRole, Type, Msg) ->
    log_gain(NewGL, OldRole, NewRole, Type, Msg);
log_gain([], _OldRole, _NewRole, _Type, _Msg) ->
    ok;
log_gain(_Data, _OldRole, _NewRole, _Type, _Msg) ->
    ?ERR("日志上传失败:~w", [{_Data, _Type, _Msg}]),
    ok.

%% 踢除相同类型项
del_same_gain(#gain{label = Label, val = Val}, List) when is_atom(Label) andalso is_integer(Val) ->
    do_del_same_gain(List, Label, []);
del_same_gain(_G, List) ->
    List.
do_del_same_gain([], _, List) ->
    List;
do_del_same_gain([#gain{label = Label, val = Val} | T], Label, List) when is_integer(Val) ->
    do_del_same_gain(T, Label, List);
do_del_same_gain([I | T], Label, List) ->
    do_del_same_gain(T, Label, [I | List]).

%% @doc 用role_gain:do来奖励或者扣除的钻石,铜钱的时候,可以直接把奖励或者扣除的列表传进来就可以自动做日志
 -spec log_assets(list() | atom() | tuple(), OldRole::#role{}, NewRole::#role{}, _Type::binary(), _Msg::binary()) -> ok.
log_assets([I | T], OldRole, NewRole, Type, Msg) ->
    log_assets(I, OldRole, NewRole, Type, Msg),
    log_assets(T, OldRole, NewRole, Type, Msg);
 %% 金币
log_assets(#gain{label = coin}, OldRole, NewRole, Type, Msg) ->
    save(coin, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = coin}, OldRole, NewRole, Type, Msg) ->
    save(coin, {OldRole, NewRole, Type, Msg});
log_assets(coin, OldRole, NewRole, Type, Msg) ->
    save(coin, {OldRole, NewRole, Type, Msg});
log_assets({?assets_coin, _}, OldRole, NewRole, Type, Msg) ->
    save(coin, {OldRole, NewRole, Type, Msg});
%% 银币
log_assets(#gain{label = silver_coin}, OldRole, NewRole, Type, Msg) ->
    save(silver_coin, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = silver_coin}, OldRole, NewRole, Type, Msg) ->
    save(silver_coin, {OldRole, NewRole, Type, Msg});
log_assets(silver_coin, OldRole, NewRole, Type, Msg) ->
    save(silver_coin, {OldRole, NewRole, Type, Msg});
log_assets({?assets_silver_coin, _}, OldRole, NewRole, Type, Msg) ->
    save(silver_coin, {OldRole, NewRole, Type, Msg});
%% 钻石
log_assets(#gain{label = gold}, OldRole, NewRole, Type, Msg) ->
   save(gold, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = gold}, OldRole, NewRole, Type, Msg) ->
   save(gold, {OldRole, NewRole, Type, Msg});
log_assets(gold, OldRole, NewRole, Type, Msg) ->
   save(gold, {OldRole, NewRole, Type, Msg});
log_assets({?assets_gold, _}, OldRole, NewRole, Type, Msg) ->
   save(gold, {OldRole, NewRole, Type, Msg});
%% 红钻石
log_assets(#gain{label = red_gold}, OldRole, NewRole, Type, Msg) ->
    save(red_gold, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = red_gold}, OldRole, NewRole, Type, Msg) ->
    save(red_gold, {OldRole, NewRole, Type, Msg});
log_assets(red_gold, OldRole, NewRole, Type, Msg) ->
    save(red_gold, {OldRole, NewRole, Type, Msg});
log_assets({?assets_red_gold, _}, OldRole, NewRole, Type, Msg) ->
    save(red_gold, {OldRole, NewRole, Type, Msg});
%% 冒险者经验
log_assets(#gain{label = exp}, OldRole, NewRole, Type, Msg) ->
    save(exp, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = exp}, OldRole, NewRole, Type, Msg) ->
    save(exp, {OldRole, NewRole, Type, Msg});
log_assets(exp, OldRole, NewRole, Type, Msg) ->
    save(exp, {OldRole, NewRole, Type, Msg});
log_assets({?assets_exp, _}, OldRole, NewRole, Type, Msg) ->
    save(exp, {OldRole, NewRole, Type, Msg});
%% 联盟荣誉
log_assets(#gain{label = guild}, OldRole, NewRole, Type, Msg) ->
   save(guild, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = guild}, OldRole, NewRole, Type, Msg) ->
   save(guild, {OldRole, NewRole, Type, Msg});
log_assets(guild, OldRole, NewRole, Type, Msg) ->
   save(guild, {OldRole, NewRole, Type, Msg});
log_assets({?assets_guild, _}, OldRole, NewRole, Type, Msg) ->
   save(guild, {OldRole, NewRole, Type, Msg});
%% 竞技积分
log_assets(#gain{label = arena_cent}, OldRole, NewRole, Type, Msg) ->
   save(arena_cent, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = arena_cent}, OldRole, NewRole, Type, Msg) ->
   save(arena_cent, {OldRole, NewRole, Type, Msg});
log_assets(arena_cent, OldRole, NewRole, Type, Msg) ->
   save(arena_cent, {OldRole, NewRole, Type, Msg});
log_assets({?assets_arena_cent, _}, OldRole, NewRole, Type, Msg) ->
   save(arena_cent, {OldRole, NewRole, Type, Msg});
%% 冠军币
log_assets(#gain{label = cluster_guess_cent}, OldRole, NewRole, Type, Msg) ->
   save(cluster_guess_cent, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = cluster_guess_cent}, OldRole, NewRole, Type, Msg) ->
   save(cluster_guess_cent, {OldRole, NewRole, Type, Msg});
log_assets(cluster_guess_cent, OldRole, NewRole, Type, Msg) ->
   save(cluster_guess_cent, {OldRole, NewRole, Type, Msg});
log_assets({?assets_cluster_guess_cent, _}, OldRole, NewRole, Type, Msg) ->
   save(cluster_guess_cent, {OldRole, NewRole, Type, Msg});
%% 巅峰币
log_assets(#gain{label = peak_guess_cent}, OldRole, NewRole, Type, Msg) ->
   save(peak_guess_cent, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = peak_guess_cent}, OldRole, NewRole, Type, Msg) ->
   save(peak_guess_cent, {OldRole, NewRole, Type, Msg});
log_assets(peak_guess_cent, OldRole, NewRole, Type, Msg) ->
   save(peak_guess_cent, {OldRole, NewRole, Type, Msg});
log_assets({?assets_peak_guess_cent, _}, OldRole, NewRole, Type, Msg) ->
   save(peak_guess_cent, {OldRole, NewRole, Type, Msg});
%% 巅峰币
%% log_assets(#gain{label = hero_soul_coin}, OldRole, NewRole, Type, Msg) ->
%%    save(hero_soul_coin, {OldRole, NewRole, Type, Msg});
%% log_assets(#loss{label = hero_soul_coin}, OldRole, NewRole, Type, Msg) ->
%%    save(hero_soul_coin, {OldRole, NewRole, Type, Msg});
%% log_assets(hero_soul_coin, OldRole, NewRole, Type, Msg) ->
%%    save(hero_soul_coin, {OldRole, NewRole, Type, Msg});
%% log_assets({?assets_hero_soul_coin, _}, OldRole, NewRole, Type, Msg) ->
%%    save(hero_soul_coin, {OldRole, NewRole, Type, Msg});
%% 圣羽
log_assets(#gain{label = feather_exchange}, OldRole, NewRole, Type, Msg) ->
   save(feather_exchange, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = feather_exchange}, OldRole, NewRole, Type, Msg) ->
   save(feather_exchange, {OldRole, NewRole, Type, Msg});
log_assets(feather_exchange, OldRole, NewRole, Type, Msg) ->
   save(feather_exchange, {OldRole, NewRole, Type, Msg});
log_assets({?assets_feather_exchange, _}, OldRole, NewRole, Type, Msg) ->
   save(feather_exchange, {OldRole, NewRole, Type, Msg});
%% 勇者凭证
log_assets(#gain{label = brave_symbol}, OldRole, NewRole, Type, Msg) ->
    save(brave_symbol, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = brave_symbol}, OldRole, NewRole, Type, Msg) ->
    save(brave_symbol, {OldRole, NewRole, Type, Msg});
log_assets(brave_symbol, OldRole, NewRole, Type, Msg) ->
    save(brave_symbol, {OldRole, NewRole, Type, Msg});
log_assets({?assets_brave_symbol, _}, OldRole, NewRole, Type, Msg) ->
    save(brave_symbol, {OldRole, NewRole, Type, Msg});
%% 竞技竞猜积分
log_assets(#gain{label = arena_guesscent}, OldRole, NewRole, Type, Msg) ->
   save(arena_guesscent, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = arena_guesscent}, OldRole, NewRole, Type, Msg) ->
   save(arena_guesscent, {OldRole, NewRole, Type, Msg});
log_assets(arena_guesscent, OldRole, NewRole, Type, Msg) ->
   save(arena_guesscent, {OldRole, NewRole, Type, Msg});
log_assets({?assets_arena_guesscent, _}, OldRole, NewRole, Type, Msg) ->
   save(arena_guesscent, {OldRole, NewRole, Type, Msg});
%% 冒险情报
log_assets(#gain{label = energy}, OldRole, NewRole, Type, Msg) ->
   save(energy, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = energy}, OldRole, NewRole, Type, Msg) ->
   save(energy, {OldRole, NewRole, Type, Msg});
log_assets(energy, OldRole, NewRole, Type, Msg) ->
   save(energy, {OldRole, NewRole, Type, Msg});
log_assets({?assets_energy, _}, OldRole, NewRole, Type, Msg) ->
   save(energy, {OldRole, NewRole, Type, Msg});
%% 将魂
log_assets(#gain{label = hero_soul}, OldRole, NewRole, Type, Msg) ->
    save(hero_soul, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = hero_soul}, OldRole, NewRole, Type, Msg) ->
    save(hero_soul, {OldRole, NewRole, Type, Msg});
log_assets(hero_soul, OldRole, NewRole, Type, Msg) ->
    save(hero_soul, {OldRole, NewRole, Type, Msg});
log_assets({?assets_hero_soul, _}, OldRole, NewRole, Type, Msg) ->
    save(hero_soul, {OldRole, NewRole, Type, Msg});
%% 橙装碎片
log_assets(#gain{label = boss_point}, OldRole, NewRole, Type, Msg) ->
    save(boss_point, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = boss_point}, OldRole, NewRole, Type, Msg) ->
    save(boss_point, {OldRole, NewRole, Type, Msg});
log_assets(boss_point, OldRole, NewRole, Type, Msg) ->
    save(boss_point, {OldRole, NewRole, Type, Msg});
log_assets({?assets_boss_point, _}, OldRole, NewRole, Type, Msg) ->
    save(boss_point, {OldRole, NewRole, Type, Msg});
%% 星魂
log_assets(#gain{label = star_hun}, OldRole, NewRole, Type, Msg) ->
    save(star_hun, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = star_hun}, OldRole, NewRole, Type, Msg) ->
    save(star_hun, {OldRole, NewRole, Type, Msg});
log_assets(star_hun, OldRole, NewRole, Type, Msg) ->
    save(star_hun, {OldRole, NewRole, Type, Msg});
log_assets({?assets_star_hun, _}, OldRole, NewRole, Type, Msg) ->
    save(star_hun, {OldRole, NewRole, Type, Msg});
%% 探宝积分
log_assets(#gain{label = star_point}, OldRole, NewRole, Type, Msg) ->
    save(star_point, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = star_point}, OldRole, NewRole, Type, Msg) ->
    save(star_point, {OldRole, NewRole, Type, Msg});
log_assets(star_point, OldRole, NewRole, Type, Msg) ->
    save(star_point, {OldRole, NewRole, Type, Msg});
log_assets({?assets_star_point, _}, OldRole, NewRole, Type, Msg) ->
    save(star_point, {OldRole, NewRole, Type, Msg});
%% 友情点
log_assets(#gain{label = friend_point}, OldRole, NewRole, Type, Msg) ->
    save(friend_point, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = friend_point}, OldRole, NewRole, Type, Msg) ->
    save(friend_point, {OldRole, NewRole, Type, Msg});
log_assets(friend_point, OldRole, NewRole, Type, Msg) ->
    save(friend_point, {OldRole, NewRole, Type, Msg});
log_assets({?assets_friend_point, _}, OldRole, NewRole, Type, Msg) ->
    save(friend_point, {OldRole, NewRole, Type, Msg});
%% 红蓝钻石
log_assets(#loss{label = red_gold_or_gold}, OldRole, NewRole, Type, Msg) ->
    save(gold, {OldRole, NewRole, Type, Msg}),
    save(red_gold, {OldRole, NewRole, Type, Msg});
log_assets(red_gold_or_gold, OldRole, NewRole, Type, Msg) ->
    save(gold, {OldRole, NewRole, Type, Msg}),
    save(red_gold, {OldRole, NewRole, Type, Msg});
log_assets({?assets_red_gold_or_gold, _}, OldRole, NewRole, Type, Msg) ->
    save(gold, {OldRole, NewRole, Type, Msg}),
    save(red_gold, {OldRole, NewRole, Type, Msg});
%% 天梯积分
log_assets(#gain{label = sky_coin}, OldRole, NewRole, Type, Msg) ->
    save(sky_coin, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = sky_coin}, OldRole, NewRole, Type, Msg) ->
    save(sky_coin, {OldRole, NewRole, Type, Msg});
log_assets(sky_coin, OldRole, NewRole, Type, Msg) ->
    save(sky_coin, {OldRole, NewRole, Type, Msg});
log_assets({?assets_sky_coin, _}, OldRole, NewRole, Type, Msg) ->
    save(sky_coin, {OldRole, NewRole, Type, Msg});
%% 经验
log_assets(#gain{label = hero_exp}, OldRole, NewRole, Type, Msg) ->
    save(hero_exp, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = hero_exp}, OldRole, NewRole, Type, Msg) ->
    save(hero_exp, {OldRole, NewRole, Type, Msg});
log_assets(hero_exp, OldRole, NewRole, Type, Msg) ->
    save(hero_exp, {OldRole, NewRole, Type, Msg});
log_assets({?assets_hero_exp, _}, OldRole, NewRole, Type, Msg) ->
    save(hero_exp, {OldRole, NewRole, Type, Msg});
%% 召唤积分
log_assets(#gain{label = recruit_hero}, OldRole, NewRole, Type, Msg) ->
    save(recruit_hero, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = recruit_hero}, OldRole, NewRole, Type, Msg) ->
    save(recruit_hero, {OldRole, NewRole, Type, Msg});
log_assets(recruit_hero, OldRole, NewRole, Type, Msg) ->
    save(recruit_hero, {OldRole, NewRole, Type, Msg});
log_assets({?assets_recruit_hero, _}, OldRole, NewRole, Type, Msg) ->
    save(recruit_hero, {OldRole, NewRole, Type, Msg});
%% 星命卡牌
log_assets(#gain{label = predict_point}, OldRole, NewRole, Type, Msg) ->
    save(predict_point, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = predict_point}, OldRole, NewRole, Type, Msg) ->
    save(predict_point, {OldRole, NewRole, Type, Msg});
log_assets(predict_point, OldRole, NewRole, Type, Msg) ->
    save(predict_point, {OldRole, NewRole, Type, Msg});
log_assets({?assets_predict_point, _}, OldRole, NewRole, Type, Msg) ->
    save(predict_point, {OldRole, NewRole, Type, Msg});
%% 先知结晶
log_assets(#gain{label = recruithigh_hero}, OldRole, NewRole, Type, Msg) ->
    save(recruithigh_hero, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = recruithigh_hero}, OldRole, NewRole, Type, Msg) ->
    save(recruithigh_hero, {OldRole, NewRole, Type, Msg});
log_assets(recruithigh_hero, OldRole, NewRole, Type, Msg) ->
    save(recruithigh_hero, {OldRole, NewRole, Type, Msg});
log_assets({?assets_recruithigh_hero, _}, OldRole, NewRole, Type, Msg) ->
    save(recruithigh_hero, {OldRole, NewRole, Type, Msg});
%% 远征勋章
log_assets(#gain{label = expedition_medal}, OldRole, NewRole, Type, Msg) ->
    save(expedition_medal, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = expedition_medal}, OldRole, NewRole, Type, Msg) ->
    save(expedition_medal, {OldRole, NewRole, Type, Msg});
log_assets(expedition_medal, OldRole, NewRole, Type, Msg) ->
    save(expedition_medal, {OldRole, NewRole, Type, Msg});
log_assets({?assets_expedition_medal, _}, OldRole, NewRole, Type, Msg) ->
    save(expedition_medal, {OldRole, NewRole, Type, Msg});
%% 精英之徽
log_assets(#gain{label = elite_coin}, OldRole, NewRole, Type, Msg) ->
    save(elite_coin, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = elite_coin}, OldRole, NewRole, Type, Msg) ->
    save(elite_coin, {OldRole, NewRole, Type, Msg});
log_assets(elite_coin, OldRole, NewRole, Type, Msg) ->
    save(elite_coin, {OldRole, NewRole, Type, Msg});
log_assets({?assets_elite_coin, _}, OldRole, NewRole, Type, Msg) ->
    save(elite_coin, {OldRole, NewRole, Type, Msg});
%% 神装碎片
log_assets(#gain{label = holy_eqm_coin}, OldRole, NewRole, Type, Msg) ->
    save(holy_eqm_coin, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = holy_eqm_coin}, OldRole, NewRole, Type, Msg) ->
    save(holy_eqm_coin, {OldRole, NewRole, Type, Msg});
log_assets(holy_eqm_coin, OldRole, NewRole, Type, Msg) ->
    save(holy_eqm_coin, {OldRole, NewRole, Type, Msg});
log_assets({?assets_holy_eqm_coin, _}, OldRole, NewRole, Type, Msg) ->
    save(holy_eqm_coin, {OldRole, NewRole, Type, Msg});
%% 皮肤碎片
log_assets(#gain{label = skin_debris}, OldRole, NewRole, Type, Msg) ->
    save(skin_debris, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = skin_debris}, OldRole, NewRole, Type, Msg) ->
    save(skin_debris, {OldRole, NewRole, Type, Msg});
log_assets(skin_debris, OldRole, NewRole, Type, Msg) ->
    save(skin_debris, {OldRole, NewRole, Type, Msg});
log_assets({?assets_skin_debris, _}, OldRole, NewRole, Type, Msg) ->
    save(skin_debris, {OldRole, NewRole, Type, Msg});
%% 跨服竞技声望
log_assets(#gain{label = cluster_coin}, OldRole, NewRole, Type, Msg) ->
    save(cluster_coin, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = cluster_coin}, OldRole, NewRole, Type, Msg) ->
    save(cluster_coin, {OldRole, NewRole, Type, Msg});
log_assets(cluster_coin, OldRole, NewRole, Type, Msg) ->
    save(cluster_coin, {OldRole, NewRole, Type, Msg});
log_assets({?assets_cluster_coin, _}, OldRole, NewRole, Type, Msg) ->
    save(cluster_coin, {OldRole, NewRole, Type, Msg});
%% 家园币
log_assets(#gain{label = home_coin}, OldRole, NewRole, Type, Msg) ->
    save(home_coin, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = home_coin}, OldRole, NewRole, Type, Msg) ->
    save(home_coin, {OldRole, NewRole, Type, Msg});
log_assets(home_coin, OldRole, NewRole, Type, Msg) ->
    save(home_coin, {OldRole, NewRole, Type, Msg});
log_assets({?assets_home_coin, _}, OldRole, NewRole, Type, Msg) ->
    save(home_coin, {OldRole, NewRole, Type, Msg});
%% 烈阳晶石
log_assets(#gain{label = hallow_refine}, OldRole, NewRole, Type, Msg) ->
    save(hallow_refine, {OldRole, NewRole, Type, Msg});
log_assets(#loss{label = hallow_refine}, OldRole, NewRole, Type, Msg) ->
    save(hallow_refine, {OldRole, NewRole, Type, Msg});
log_assets(hallow_refine, OldRole, NewRole, Type, Msg) ->
    save(hallow_refine, {OldRole, NewRole, Type, Msg});
log_assets({?assets_hallow_refine, _}, OldRole, NewRole, Type, Msg) ->
    save(hallow_refine, {OldRole, NewRole, Type, Msg});
%% 全部
log_assets(all, OldRole, NewRole, Type, Msg) ->
    save(gold, {OldRole, NewRole, Type, Msg}),
    save(red_gold, {OldRole, NewRole, Type, Msg}),
    save(coin, {OldRole, NewRole, Type, Msg}),
    save(silver_coin, {OldRole, NewRole, Type, Msg}),
    save(energy, {OldRole, NewRole, Type, Msg}),
    save(arena_cent, {OldRole, NewRole, Type, Msg}),
    save(cluster_guess_cent, {OldRole, NewRole, Type, Msg}),
    save(peak_guess_cent, {OldRole, NewRole, Type, Msg}),
    save(hero_soul_coin, {OldRole, NewRole, Type, Msg}),
    save(feather_exchange, {OldRole, NewRole, Type, Msg}),
    save(brave_symbol, {OldRole, NewRole, Type, Msg}),
    save(arena_guesscent, {OldRole, NewRole, Type, Msg}),
    save(guild, {OldRole, NewRole, Type, Msg}),
    save(boss_point, {OldRole, NewRole, Type, Msg}),
    save(star_hun, {OldRole, NewRole, Type, Msg}),
    save(star_point, {OldRole, NewRole, Type, Msg}),
    save(sky_coin, {OldRole, NewRole, Type, Msg}),
    save(recruit_hero, {OldRole, NewRole, Type, Msg}),
    save(recruithigh_hero, {OldRole, NewRole, Type, Msg}),
    save(expedition_medal, {OldRole, NewRole, Type, Msg}),
    save(elite_coin, {OldRole, NewRole, Type, Msg}),
    save(holy_eqm_coin, {OldRole, NewRole, Type, Msg}),
    save(skin_debris, {OldRole, NewRole, Type, Msg}),
    save(cluster_coin, {OldRole, NewRole, Type, Msg}),
    save(home_coin, {OldRole, NewRole, Type, Msg}),
    save(hallow_refine, {OldRole, NewRole, Type, Msg}),
    save(friend_point, {OldRole, NewRole, Type, Msg});
log_assets(_, _OldRole, _NewRole, _Type, _Msg) -> ok.

%% @doc 获得道具
-spec gain_item(list()|tuple(), #role{}, binary()) -> ok.
gain_item(L, Role, Type) ->
    gain_item(L, Role, Type, <<>>).
gain_item([I | T], Role, Type, Msg) ->
    gain_item(I, Role, Role, Type, Msg),
    gain_item(T, Role, Type, Msg);
gain_item(_, _Role, _Type, _Msg) -> ok.

-spec gain_item(list()|tuple(), #role{}, #role{}, binary()) -> ok.
gain_item([I | T], OldRole, Role, Type, Msg) ->
    gain_item(I, OldRole, Role, Type, Msg),
    gain_item(T, OldRole, Role, Type, Msg);
gain_item(#gain{label = items, val = Items}, OldRole, Role, Type, Msg) ->
    gain_item(Items, OldRole, Role, Type, Msg);
gain_item(#gain{label = item_base_id, val = BaseIds}, OldRole, Role, Type, Msg) ->
    gain_item(BaseIds, OldRole, Role, Type, Msg);
gain_item(#gain{label = item_base_id_to_bag, val = BaseIds}, OldRole, Role, Type, Msg) ->
    gain_item(BaseIds, OldRole, Role, Type, Msg);
%%gain_item(#gain{label = item_base_id_to_eqm_bag, val = BaseIds}, OldRole, Role, Type, Msg) ->
%%    gain_item(BaseIds, OldRole, Role, Type, Msg);
gain_item(#gain{label = items_to_bag, val = BaseIds}, OldRole, Role, Type, Msg) ->
    gain_item(BaseIds, OldRole, Role, Type, Msg);
gain_item(#gain{label = items_to_partner_bag, val = BaseIds}, OldRole, Role, Type, Msg) ->
    gain_item(BaseIds, OldRole, Role, Type, Msg);
gain_item(#gain{label = partner_chip_id, val = BaseIds}, OldRole, Role, Type, Msg) ->
    gain_item(BaseIds, OldRole, Role, Type, Msg);
gain_item(#gain{label = use_item, val = BaseIds}, OldRole, Role, Type, Msg) ->
    gain_item(BaseIds, OldRole, Role, Type, Msg);
gain_item(#gain{label = holiday_item, val = BaseIds}, OldRole, Role, Type, Msg) ->
    gain_item(BaseIds, OldRole, Role, Type, Msg);
gain_item(Item = #item{}, _OldRole, Role, Type, Msg) ->
    save(gain_item, {Role, Item, Type, Msg});
gain_item({ItemBid, Num}, OldRole, Role, Type, Msg) ->
    case item_data:assets_code2atom(ItemBid) of
        undefined ->
            save(gain_item, {Role, {ItemBid, Num}, Type, Msg});
        Label ->
            ?INFO("[~ts]道具获得日志里包含了资产:~w, Type:~w, Msg:~ts", [Role#role.name, {ItemBid, Label, Num}, Type, Msg]),
            log_assets(#gain{label = Label, val = Num}, OldRole, Role, Type, Msg)
    end;
gain_item({ItemBid, _Bind, Num}, OldRole, Role, Type, Msg) ->
    gain_item({ItemBid, Num}, OldRole, Role, Type, Msg);
gain_item(_, _OldRole, _NewRole, _Type, _Msg) -> ok.

%% @doc 消耗道具
-spec loss_item(list()|tuple(), #role{}, binary()) -> ok.
loss_item(L, Role, Type) ->
    loss_item(L, Role, Type, <<>>).
loss_item([I | T], Role, Type, Msg) ->
    loss_item(I, Role, Role, Type, Msg),
    loss_item(T, Role, Type, Msg);
loss_item(_, _Role, _Type, _Msg) -> ok.

loss_item([I | T], OldRole, Role, Type, Msg) ->
    loss_item(I, OldRole, Role, Type, Msg),
    loss_item(T, OldRole, Role, Type, Msg);
loss_item(#loss{label = item_base_id, val = BaseIds}, OldRole, Role, Type, Msg) ->
    loss_item(BaseIds, OldRole, Role, Type, Msg);
loss_item(#loss{label = holiday_item, val = BaseIds}, OldRole, Role, Type, Msg) ->
    loss_item(BaseIds, OldRole, Role, Type, Msg);
loss_item(#loss{label = item_base_id_from_eqm, val = BaseIds}, OldRole, Role, Type, Msg) ->
    loss_item(BaseIds, OldRole, Role, Type, Msg);
loss_item(#loss{label = pet_item_base_id, val = BaseIds}, OldRole, Role, Type, Msg) ->
    loss_item(BaseIds, OldRole, Role, Type, Msg);
loss_item(Loss = #loss{label = item_id, val = [{ItemId, Num} | Other]}, OldRole, Role, Type, Msg) ->
    case package:find(by_id, ItemId, OldRole#role.p_bag) of
        {ok, #item{base_id = BaseId}} ->
            save(loss_item, {Role, {BaseId, Num}, Type, Msg}),
            loss_item(Loss#loss{val = Other}, OldRole, Role, Type, Msg);
        _ -> ok
    end;
loss_item(Loss = #loss{label = eqm_item_id, val = [{ItemId, Num} | Other]}, OldRole, Role, Type, Msg) ->
    case package:find(by_id, ItemId, OldRole#role.p_eqm) of
        {ok, #item{base_id = BaseId}} ->
            save(loss_item, {Role, {BaseId, Num}, Type, Msg}),
            loss_item(Loss#loss{val = Other}, OldRole, Role, Type, Msg);  %% 多个物品的时候，每个都得记录上
        _ -> ok
    end;
loss_item(Loss = #loss{label = pet_item_id, val = [{ItemId, Num} | Other]}, OldRole, Role, Type, Msg) ->
    case package:find(by_id, ItemId, OldRole#role.pet_bag) of
        {ok, #item{base_id = BaseId}} ->
            save(loss_item, {Role, {BaseId, Num}, Type, Msg}),
            loss_item(Loss#loss{val = Other}, OldRole, Role, Type, Msg);
        _ -> ok
    end;
loss_item(Item = #item{}, _OldRole, Role, Type, Msg) ->
    save(loss_item, {Role, Item, Type, Msg});
loss_item({ItemBid, Num}, OldRole, Role, Type, Msg) ->
    case item_data:assets_code2atom(ItemBid) of
        undefined ->
            save(loss_item, {Role, {ItemBid,Num}, Type, Msg});
        Label ->
            ?INFO("[~ts]道具扣除日志里包含了资产:~w, Type:~w, Msg:~ts", [Role#role.name, {ItemBid, Label, Num}, Type, Msg]),
            log_assets(#loss{label = Label, val = Num}, OldRole, Role, Type, Msg)
    end;
loss_item({ItemBid,_Bind,Num}, OldRole, Role, Type, Msg) ->
    loss_item({ItemBid, Num}, OldRole, Role, Type, Msg);
loss_item(_, _OldRole, _Role, _Type, _Msg) -> ok.

%% @doc 设置日志写入缓冲 和 buff_commit/0 配对使用
buff_start() ->
    util:apply_begin(?app_key).

%% @doc 释放日志写入缓冲
buff_clean() ->
    util:apply_clean(?app_key).

buff_clean_all() ->
    case util:apply_clean_all(?app_key) of
        undefined -> ok;
        [] -> ok;
        L -> ?ERR("缓冲调用未被清除~w", [L])
    end.
%% @doc查看缓冲区(测试用
show_buff() ->
    get(?app_key).


%% @doc 提交日志写入缓存 和 buff_start/0 配对使用
buff_commit() ->
    util:apply_commit(?app_key).


chat(Role, Type, Target, Content, Keywords) ->
    save(chat, {Role, Type, Target, Content, Keywords}).

%% @doc 写日志，带缓冲控制
-spec save(atom(), tuple()) -> ok.

%% ----------------- 以下为直接上报到flume服务器日志--------------------------------

%% 钻石日志  Type:类型(如商城购买) Msg:备注信息
save(gold, {#role{assets = #assets{gold = OldGold}}, Role = #role{assets = #assets{gold = NewGold}}, Type, Msg}) when OldGold =/= NewGold ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Gold = NewGold - OldGold,
    Log = Log0#{"category" => <<"钻石"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Gold, "quantity_before" => OldGold},
    do_save(log_mgr, write, [Log]);
save(gold, _) -> ok;

%% 红钻日志  Type:类型(如商城购买) Msg:备注信息
save(red_gold, {#role{assets = #assets{red_gold = OldGold}}, Role = #role{assets = #assets{red_gold = NewGold}}, Type, Msg}) when OldGold =/= NewGold ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Gold = NewGold - OldGold,
    Log = Log0#{"category" => <<"红钻"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Gold, "quantity_before" => OldGold},
    do_save(log_mgr, write, [Log]);
save(red_gold, _) -> ok;

%% 铜钱日志  Type:类型(如商城购买) Msg:备注信息
save(coin, {#role{assets = #assets{coin = OldVal}}, Role = #role{assets = #assets{coin = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"金币"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(coin, _) -> ok;

%% 银币日志  Type:类型(如商城购买) Msg:备注信息
save(silver_coin, {#role{assets = #assets{silver_coin = OldVal}}, Role = #role{assets = #assets{silver_coin = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"银币"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(silver_coin, _) -> ok;

%% 冒险者经验  Type:类型(如商城购买) Msg:备注信息
%% save(exp, {#role{assets = #assets{exp = OldVal}}, Role = #role{assets = #assets{exp = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
%%     Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
%%     Val = NewVal - OldVal,
%%     Log = Log0#{"category" => <<"冒险者经验"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
%%     do_save(log_mgr, write, [Log]);
save(exp, _) -> ok;

%% 冒险情报  Type:类型(如商城购买) Msg:备注信息
save(energy, {#role{assets = #assets{energy = OldVal}}, Role = #role{assets = #assets{energy = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"experience">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"冒险情报"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(energy, _) -> ok;

%% 帮贡日志  Type:类型(如商城购买) Msg:备注信息
save(guild, {#role{assets = #assets{guild = OldVal}}, Role = #role{assets = #assets{guild = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"联盟贡献"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(guild, _) -> ok;

%% 竞技积分  Type:类型(如商城购买) Msg:备注信息
save(arena_cent, {#role{assets = #assets{arena_cent = OldVal}}, Role = #role{assets = #assets{arena_cent = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"竞技声望"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(arena_cent, _) -> ok;

%% 冠军币  Type:类型(如商城购买) Msg:备注信息
save(cluster_guess_cent, {#role{assets = #assets{cluster_guess_cent = OldVal}}, Role = #role{assets = #assets{cluster_guess_cent = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"冠军币"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(cluster_guess_cent, _) -> ok;

%% 冠军币  Type:类型(如商城购买) Msg:备注信息
save(peak_guess_cent, {#role{assets = #assets{peak_guess_cent = OldVal}}, Role = #role{assets = #assets{peak_guess_cent = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"巅峰币"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(peak_guess_cent, _) -> ok;

%% 英魂之心  Type:类型(如商城购买) Msg:备注信息
save(hero_soul_coin, {#role{assets = #assets{hero_soul_coin = OldVal}}, Role = #role{assets = #assets{hero_soul_coin = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"英魂之心"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(hero_soul_coin, _) -> ok;

%% 圣羽  Type:类型(如商城购买) Msg:备注信息
save(feather_exchange, {#role{assets = #assets{feather_exchange = OldVal}}, Role = #role{assets = #assets{feather_exchange = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"圣羽"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(feather_exchange, _) -> ok;

%% 勇者凭证  Type:类型(如商城购买) Msg:备注信息
save(brave_symbol, {#role{assets = #assets{brave_symbol = OldVal}}, Role = #role{assets = #assets{brave_symbol = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"勇者凭证"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(brave_symbol, _) -> ok;

%% 竞技竞猜积分  Type:类型(如商城购买) Msg:备注信息
save(arena_guesscent, {#role{assets = #assets{arena_guesscent = OldVal}}, Role = #role{assets = #assets{arena_guesscent = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"竞猜积分"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(arena_guesscent, _) -> ok;

%% 神格
save(hero_soul, {#role{assets = #assets{hero_soul = OldVal}}, Role = #role{assets = #assets{hero_soul = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"神格"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(hero_soul, _) -> ok;

%% BOSS积分
save(boss_point, {#role{assets = #assets{boss_point = OldVal}}, Role = #role{assets = #assets{boss_point = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"橙装碎片"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(boss_point, _) -> ok;

%% 星魂
save(star_hun, {#role{assets = #assets{star_hun = OldVal}}, Role = #role{assets = #assets{star_hun = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"星魂"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(star_hun, _) -> ok;

%% 探宝积分
save(star_point, {#role{assets = #assets{star_point = OldVal}}, Role = #role{assets = #assets{star_point = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"探宝积分"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(star_point, _) -> ok;

%% 友情点
save(friend_point, {#role{assets = #assets{friend_point = OldVal}}, Role = #role{assets = #assets{friend_point = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"友情点"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(friend_point, _) -> ok;

%% 天梯积分
save(sky_coin, {#role{assets = #assets{sky_coin = OldVal}}, Role = #role{assets = #assets{sky_coin = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"天梯积分"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(sky_coin, _) -> ok;

%% 英雄经验
save(hero_exp, {#role{assets = #assets{hero_exp = OldVal}}, Role = #role{assets = #assets{hero_exp = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"experience">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"英雄经验"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(hero_exp, _) -> ok;

%% 召唤积分
save(recruit_hero, {#role{assets = #assets{recruit_hero = OldVal}}, Role = #role{assets = #assets{recruit_hero = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"召唤积分"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(recruit_hero, _) -> ok;

%% 先知结晶
save(recruithigh_hero, {#role{assets = #assets{recruithigh_hero = OldVal}}, Role = #role{assets = #assets{recruithigh_hero = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"先知结晶"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(recruithigh_hero, _) -> ok;

%% 星命卡牌
save(predict_point, {#role{assets = #assets{predict_point = OldVal}}, Role = #role{assets = #assets{predict_point = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"星命卡牌"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(predict_point, _) -> ok;

%% 远征勋章
save(expedition_medal, {#role{assets = #assets{expedition_medal = OldVal}}, Role = #role{assets = #assets{expedition_medal = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"远征勋章"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(expedition_medal, _) -> ok;

%% 精英之徽
save(elite_coin, {#role{assets = #assets{elite_coin = OldVal}}, Role = #role{assets = #assets{elite_coin = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"荣誉徽章"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(elite_coin, _) -> ok;

%% 神装碎片
save(holy_eqm_coin, {#role{assets = #assets{holy_eqm_coin = OldVal}}, Role = #role{assets = #assets{holy_eqm_coin = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"神装碎片"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(holy_eqm_coin, _) -> ok;

%% 皮肤碎片
save(skin_debris, {#role{assets = #assets{skin_debris = OldVal}}, Role = #role{assets = #assets{skin_debris = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"皮肤碎片"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(skin_debris, _) -> ok;

%% 跨服竞技声望
save(cluster_coin, {#role{assets = #assets{cluster_coin = OldVal}}, Role = #role{assets = #assets{cluster_coin = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"跨服竞技声望"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(cluster_coin, _) -> ok;

%% 家园币
save(home_coin, {#role{assets = #assets{home_coin = OldVal}}, Role = #role{assets = #assets{home_coin = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"家园币"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(home_coin, _) -> ok;

%% 烈阳晶石
save(hallow_refine, {#role{assets = #assets{hallow_refine = OldVal}}, Role = #role{assets = #assets{hallow_refine = NewVal}}, Type, Msg}) when OldVal =/= NewVal ->
    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
    Val = NewVal - OldVal,
    Log = Log0#{"category" => <<"烈阳晶石"/utf8>>, "project" => Type, "info" => Msg, "op_count" => Val, "quantity_before" => OldVal},
    do_save(log_mgr, write, [Log]);
save(hallow_refine, _) -> ok;

%% 道具产出流水   Type:类型(如商城购买)
save(gain_item, {Role, #item{base_id = ItemBid, quantity = Num}, Type, Msg}) ->
    save(gain_item, {Role, {ItemBid, Num}, Type, Msg});
save(gain_item, {Role, {ItemBid, Num}, Type, Msg}) ->
    Log0 = log_util:role_to_map(Role, <<"virtual-items">>),
    ItemName = item:attr(name, ItemBid),
    Log = Log0#{"item_id" => ItemBid, "item_name" => ItemName, "type_name" => Type, "op_count" => Num, "info" => Msg},
    do_save(log_mgr, write, [Log]);

%% 道具消耗流水   Type:类型(如伙伴升级)
save(loss_item, {Role, #item{base_id = ItemBid, quantity = Num}, Type, Msg}) ->
    save(loss_item, {Role, {ItemBid, Num}, Type, Msg});
save(loss_item, {Role, {ItemBid, Num}, Type, Msg}) ->
    Log0 = log_util:role_to_map(Role, <<"virtual-items">>),
    ItemName = item:attr(name, ItemBid),
    Log = Log0#{"item_id" => ItemBid, "item_name" => ItemName, "type_name" => Type, "op_count" => -Num, "info" => Msg},
    do_save(log_mgr, write, [Log]);

%% 角色升级
save(uplev, {Role = #role{lev = Lev, assets = #assets{exp = Exp}}}) ->
    Log0 = log_util:role_to_map(Role, <<"level-up">>),
    Log = Log0#{"currently_exp" => Exp, "exp" => role_career_data:get_exp(Lev)},
    do_save(log_mgr, write, [Log]);

%% 任务日志 Operate:进度(0:开始1:结束2:放弃)
save(task, {Role, Operate, TaskId}) ->
    case quest_data:get(TaskId) of
        #quest_data{id = 33031, type = Type} ->
            save(task, {Role, Operate, TaskId, <<"a">>, Type, quest_data:type_name(Type), <<>>});
        #quest_data{name = TaskName, type = Type} ->
            save(task, {Role, Operate, TaskId, TaskName, Type, quest_data:type_name(Type), <<>>});
        _ -> skip
    end;
save(task, {Role, Operate, TaskId, TaskName, TypeId, TypeName, Reason}) ->
    Log0 = log_util:role_to_map(Role, <<"task-log">>),
    Log = Log0#{"operate" => Operate, "task_id" => TaskId, "name" => TaskName, "type_id"=>TypeId, "type"=>TypeName, "reason"=>Reason, "result" => 1},
    do_save(log_mgr, write, [Log]);

%% 自定义日志 EvtName:装备强化 Data::map() | list()
save(custom, {Role, EvtName, Data = #{}}) ->
    save(custom, {Role, EvtName, maps:to_list(Data)});
save(custom, {Role, EvtName, Data}) ->
    Log0 = log_util:role_to_map(Role, <<"custom-event">>),
    Log = Log0#{"event_name" => EvtName, "comments" => {struct, Data}},
    do_save(log_mgr, write, [Log]);

%% 参与活动日志 Type:类型(如联盟战) Name:名称(如联盟战) Ret:结果(0:开始 1:完成)
save(join, {Role, Type, Name}) ->
    save(join, {Role, Type, Name, 1});
save(join, {Role, Type, Name, Ret}) ->
    Log0 = log_util:role_to_map(Role, <<"join-log">>),
    Log = Log0#{"type" => Type, "name" => Name, "result"=>Ret},
    do_save(log_mgr, write, [Log]);
save(join, {Role, Type, Name, Ret, Power}) ->
    Log0 = log_util:role_to_map(Role, <<"join-log">>),
    Log = Log0#{"type" => Type, "name" => Name, "result"=>Ret, "power"=> Power},
    do_save(log_mgr, write, [Log]);
save(join, {Role, Type, Name, Ret, Power, Info}) ->
    Log0 = log_util:role_to_map(Role, <<"join-log">>),
    Log = Log0#{"type" => Type, "name" => Name, "result"=>Ret, "power"=> Power, "info" => Info},
    do_save(log_mgr, write, [Log]);

%% pvp对点日志
save(pvp, {Role, Type, Round, RoundRet, Ret, Mark, Phase, PhaseMark, ExtInfo}) ->
    Log0 = log_util:role_to_map(Role, <<"pvp">>),
    Log = Log0#{"type" => Type, "bout" => max(1, Round), "bout_result"=>RoundRet, "result" => Ret, "mark"=>Mark, "phase"=>Phase, "phase_mark"=>PhaseMark, "info"=>ExtInfo},
    do_save(log_mgr, write, [Log]);

%% 星河神殿日志
save(primus, {Role, Type, Round, RoundRet, Ret, Mark, Phase, PhaseMark, ExtInfo}) ->
    Log0 = log_util:role_to_map(Role, <<"primus">>),
    Log = Log0#{"type" => Type, "bout" => max(1, Round), "bout_result"=>RoundRet, "result" => Ret, "mark"=>Mark, "phase"=>Phase, "phase_mark"=>PhaseMark, "info"=>ExtInfo},
    do_save(log_mgr, write, [Log]);

%% 充值日志
save(pay, {Role, Opt = #{sn:=Sn, currency_type:=CurrencyType, money:=CurrencyAmount, category:=PayCateGory, package_id:=PackageId, pay_channel:=PayChannel, gold:=VirtualAmount, channel:=Channel}}) when Sn =/= <<>> ->
    Log0 = log_util:role_to_map(Role, <<"payment">>),
    Amount = maps:get(db_money, Opt, CurrencyAmount),
    Log = Log0#{order_id => Sn, currency_type => CurrencyType, currency_amount => Amount, pay_category => PayCateGory, package_name => util:to_binary(PackageId), pay_channel => PayChannel, virtual_amount => VirtualAmount, "channel_name" := Channel},
    do_save(log_mgr, write, [Log]);

%% 登录日志
save(login, {Role = #role{getui_cid = GetuiCid}}) ->
    Log1 = log_util:role_to_map(Role, <<"login">>),
    Log = Log1#{getui_cid => GetuiCid},
    do_save(log_mgr, write, [Log]);

%% 退出日志
save(logout, {Role = #role{}}) ->
    Log = log_util:role_to_map(Role, <<"session">>),
    do_save(log_mgr, write, [Log]);

%% 退出时上传玩家数据日志
save(logout_role_info, {Role = #role{}}) ->
    Comments =  [{msg, to_role_info_comments(Role)}],
    save(custom, {Role, <<"logout_role_info">>, Comments});

%% 邮件日志(发邮件时)
save(log_mail, {#mail{to = {ToRid, ToSrvId}, sess = {Id, _}, subject = Subject, content = Content, assets = Assets, items = Items0, source = Source}}) ->
    Items = [{Bid, Num} || #item{base_id = Bid, quantity = Num} <- Items0],
    Rewards = Assets ++ Items,
    ItemsMsg = unicode:characters_to_binary(string:join([?S("~ts(~w):数量:~w", [item:attr(name, Bid), Bid, Num]) || {Bid, Num} <- Rewards], "</br>")),
    Log0 = log_util:role_to_map(#{id=>ToRid, srv_id=>ToSrvId, name=> <<"--">>}, <<"mail">>),
    Log = Log0#{title => Subject, content => Content, options => ItemsMsg, info => util:fbin("id:~w,source:~ts", [Id, Source]), op_type => <<"发送"/utf8>>},
    do_save(log_mgr, write, [Log]);
    %% Data = [{mail_id,Id},{subject,Subject}, {content, Content}, {assets_msg, ItemsMsg}, {source, Source}],
    %% save(custom, {#{id=>ToRid, srv_id=>ToSrvId, name=> <<"--">>}, <<"mail">>, Data});

%% 邮件日志(领取时)
save(log_mail, {Role = #role{channel = Channel}, #mail{sess = {Id, _}, to = {ToRid, ToSrvId}, type = Type, from_name = FromName, group_id = GroupId, subject = Subject, content = Content, assets = Assets, items = Items0, source = Source}}) ->
    Items = [{Bid, Num} || #item{base_id = Bid, quantity = Num} <- Items0],
    Rewards = Assets ++ Items,
    ItemsMsg = unicode:characters_to_binary(string:join([?S("~ts(~w):数量:~w", [item:attr(name, Bid), Bid, Num]) || {Bid, Num} <- Rewards], "</br>")),
    Log0 = log_util:role_to_map(Role, <<"mail">>),
    Log = Log0#{title => Subject, content => Content, options => ItemsMsg, info => util:fbin("id:~w,source:~ts", [Id, Source]), op_type => <<"领取附件"/utf8>>},
    do_save(log_mgr, write, [Log]),
    %% Data = [{mail_id,Id},{subject,Subject}, {content, Content}, {assets_msg, ItemsMsg}, {source, Source}],
    %% save(custom, {Role, <<"mail">>, Data}),
    %% 领时时也写一下本地数据库
    Gold = list_util:keyfind(item_data:assets_atom2code(gold), Assets, 0),
    Coin = list_util:keyfind(item_data:assets_atom2code(coin), Assets, 0),
    DbAssetsMsg = string:join([?S("~ts:~w",[item_data:assets_code2name(Code), Val]) || {Code,Val} <- Assets], "</br>"),
    DbItemsMsg = string:join([?S("~ts(~w):数量:~w", [item:attr(name, Bid), Bid, Num]) || {Bid, Num} <- Items], "</br>"),
    do_save(db_buffer, send_query, [log_mail, undefined, [Id, GroupId, Type, FromName, ToRid, ToSrvId, Channel, Gold, Coin, Subject, Content, DbAssetsMsg, DbItemsMsg, date:unixtime(), Source]]);

%% 角色加速
save(log_up_speed, {Role, Count}) ->
    Data = [{count, Count}],
    save(custom, {Role, <<"up_speed">>, Data});
save(log_up_speed, {Role, Count, Diff}) ->
    Data = [{count, Count}, {time, Diff}],
    save(custom, {Role, <<"up_speed">>, Data});

%% 排行榜类
save(rank, {RType, Idx, {Rid,SrvId}, Name, Val, Comments}) ->
    Log0 = log_util:role_to_map(#{id=>Rid, srv_id=>SrvId, name => Name}, <<"rank-list">>),
    Log = Log0#{type => log_rank:rank_name(RType), value => Val, rank => Idx, comments => Comments},
    do_save(log_mgr, write, [Log]);

%% 英雄日志  Source:: <<"召唤">> | <<"合成">>
save(log_partner, {Role, #partner{bid = PartnerBid, name = Name}}) ->
    Log0 = log_util:role_to_map(Role, <<"pet">>),
    Event = util:fbin(?T("获得伙伴:~w"), [PartnerBid]),
    Log = Log0#{
        "pet_id" => PartnerBid
        ,"pet_name" => Name
        ,"event_type" => ?T("获得伙伴")
        ,"event" => ?T("获得伙伴")
        ,"info" => Event
    },
    do_save(log_mgr, write, [Log]);

%% 英雄日志  Source:: <<"召唤">> | <<"合成">>
save(log_partner_num, {Role, Star, Num, Msg}) ->
    Log0 = log_util:role_to_map(Role, <<"pet">>),
    EventType = util:fbin(?T("~w星"), [Star]),
    Event = util:fbin(?T("~w"), [Num]),
    PetId = 100001 + Star - 3,
    Log = Log0#{
        "pet_id" => PetId
        ,"pet_name" => util:fbin(?T("~w星伙伴数量"), [Star])
        ,"event_type" => EventType
        ,"event" => ?T("当前状态")
        ,"info" => Msg
        ,"ext" => Event
    },
    do_save(log_mgr, write, [Log]);

%% 战力日志
save(role_power_info, {Role = #role{max_power = MaxPower, assets = #assets{gold = Gold}}}) ->
    Log0 = log_util:role_to_map(Role, <<"combat-eff">>),
    Log = Log0#{
        "power" => MaxPower
        ,"currency" => Gold
        ,"schedule" => 0.0
        ,"type" => ?LS("历史最大战力")
        ,"info" => <<>>
        ,"gain" => <<>>
        ,"bak_type" => 0
    },
    do_save(log_mgr, write, [Log]);
save(role_power_info, {Role = #role{max_power = MaxPower, assets = #assets{gold = Gold}}, Type, ScheduleT, WorldLev}) ->
    Log0 = log_util:role_to_map(Role, <<"combat-eff">>),
    Schedule = util:round(ScheduleT * 100) / 100,
    Log = Log0#{
        "power" => MaxPower
        ,"currency" => Gold
        ,"schedule" => Schedule
        ,"type" => Type
        ,"info" => WorldLev
        ,"gain" => <<>>
        ,"bak_type" => 0
    },
    do_save(log_mgr, write, [Log]);
save(role_power_info, {Role = #role{max_power = MaxPower, assets = #assets{gold = Gold}}, Type, ScheduleT, WorldLev, LogInfo}) ->
    Log0 = log_util:role_to_map(Role, <<"combat-eff">>),
    Schedule = util:round(ScheduleT * 100) / 100,
    Log = Log0#{
        "power" => MaxPower
        ,"currency" => Gold
        ,"schedule" => Schedule
        ,"type" => Type
        ,"info" => WorldLev
        ,"gain" => <<>>
        ,"bak_type" => 0
        ,"ext" => LogInfo
    },
    do_save(log_mgr, write, [Log]);

save(chat, {Role, Type, Target, Content, Keywords}) ->
    Log0 = log_util:role_to_map(Role, <<"chat">>),
    Log = Log0#{
        "type" => get_channel_name(Type)
        ,"content" => Content
        ,"target" => Target
        ,"keyword" => gen_keyword_str(Keywords)
    },
    do_save(log_mgr, write, [Log]);

%% 伙伴培养日志
save(partner,{Role, _Partner = #partner{bid = PartnerBid, name = Name}, EventType, Event}) when is_binary(EventType) ->
    Log0 = log_util:role_to_map(Role, <<"pet">>),
    Log = Log0#{
        "pet_id" => PartnerBid
        ,"pet_name" => Name
        ,"event_type" => EventType
        ,"event" => EventType
        ,"info" => Event
    },
    do_save(log_mgr, write, [Log]);

%% 伙伴培养日志
save(partner,{Role, OldPartner = #partner{bid = PartnerBid, name = Name}, Partner,  EventType, Event}) ->
    Log0 = log_util:role_to_map(Role, <<"pet">>),
    Log = Log0#{
        "pet_id" => PartnerBid
        ,"pet_name" => Name
        ,"event_type" => EventType
        ,"event" => EventType
        ,"info" => Event
        ,"old_pet" => unicode:characters_to_binary(pet_log(OldPartner))
        ,"new_pet" => unicode:characters_to_binary(pet_log(Partner))
    },
    do_save(log_mgr, write, [Log]);

%% 商城日志
save(shop, {Role, Type, ItemBid, ItemNum, AssetsType, AssetsVal, Msg}) ->
    ItemName = item:attr(name, ItemBid),
    AssetsName = if
        is_integer(AssetsType) -> 
            case item_data:get(AssetsType) of 
                #item_base{name = AssetsName1} -> AssetsName1;
                _ -> ?LS("未知")
            end;
        is_atom(AssetsType) -> item_data:assets_atom2name(AssetsType);
        true -> AssetsType
    end,
    Log0 = log_util:role_to_map(Role, <<"shop">>),
    Log = Log0#{
        "type" => Type
        ,"item_id" => ItemBid
        ,"item_name" => ItemName
        ,"item_count" => ItemNum
        ,"category" => AssetsName
        ,"category_count" => AssetsVal
        ,"info" => Msg
    },
    do_save(log_mgr, write, [Log]);

%% 个性设置
save(log_profile, {GL, Role, NRole, Type, Msg}) ->
    Data = [{msg, Msg}],
    log_gain(GL, Role, NRole, Type, Msg),
    save(custom, {Role, <<"profile">>, Data});

%% 日程
save(log_agenda, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"agenda">>, Data});

%% 金币市场
save(market_gold, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"market_gold">>, Data});

%% 银币市场
save(market_silver, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"market_silver">>, Data});

%% 伙伴升星
save(partner_star, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"partner_star">>, Data});

%% 个推礼包
save(personal_gift_cyb, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"personal_gift_cyb">>, Data});

%% 个推礼包
save(personal_gift_cyb_test, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"personal_gift_cyb_test">>, Data});

%% 个推礼包
save(personal_gift, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"personal_gift">>, Data});

%% 个推礼包(测试用)
save(test_personal_gift, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"test_personal_gift">>, Data});

%% 回归玩家首次登录
save(return_new_login, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"return_new_login">>, Data});

%% 回归玩家首次充值
save(return_new_charge, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"return_new_charge">>, Data});

%% 元旦返利剩余返利钻石数量
save(charge_rebate_residue, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"charge_rebate_residue">>, Data});

%% 多轮自选不放回抽奖情况
save(optional_lottery_info, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"optional_lottery_info">>, Data});

%% 新春锦鲤
save(holiday_lucky_dog_info, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"holiday_lucky_dog_info">>, Data});

%% 定时领奖
save(fire_time_award, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"fire_time_award">>, Data});

%% 水晶等级
save(resonate_cystal_lev, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"resonate_cystal_lev">>, Data});

%% 水晶槽位
save(resonate_cystal_cell, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"resonate_cystal_cell">>, Data});

%% 伙伴置换
save(partner_convert, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"partner_convert">>, Data});

%% 举报记录
save(report, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"report">>, Data});

%% 舒适度
save(soft, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"home_soft">>, Data});

%% 矿战相关
save(mine, {Role, Msg}) ->
    Data = [{msg, Msg}],
    save(custom, {Role, <<"mine">>, Data});

save(combat_end, {VipLev, NewName, BStar, CombatName, Num}) ->
    Platform = sys_env:get(platform),
    ZoneId = sys_env:get(zone_id),
    Log = #{
        "product_name" => ?GAME_NAME
        ,"platform_name" => erlang:list_to_binary(Platform)
        ,"gameserver_no" => ZoneId
        ,"date_time" => log_util:date_time()
        ,"header_type" => <<"formation">>
        ,"chr_level_vip" => VipLev
        ,"name" => NewName
        ,"star" => BStar
        ,"type" => CombatName
        ,"num" => Num
        ,"log_type" => 2
    },
    do_save(log_mgr, write, [Log]);
%%---------------------- 以下直接存到数据库日志 ----------------------

%% 客户端报错日志
save(log_cli_error, {#role{id = {Rid, SrvId}, channel = Channel}, ErrMsg}) ->
    do_save(db_buffer, send_query, [log_cli_error, undefined, [Rid, SrvId, Channel, ErrMsg]]);

save(_Type, _Data) ->
    ok.

apply_log(Role, {log_up_speed, Count}) ->
    save(log_up_speed, {Role, Count}),
    ok;
apply_log(Role, {log_up_speed, Count, Diff}) ->
    case var:get_var(Role, day, log_up_speed, 0) of
	0 ->
	    save(log_up_speed, {Role, Count, Diff}),
	    {ok, var:set_var(Role, day, log_up_speed, 1)};
	_ ->
            ok 
    end;
apply_log(_Role, _Log) ->
    ok.

%%--------------------- ----------------------
%% 内部方法
do_save(Mod, Fun, Args) ->
    case get(?app_key) of
        undefined -> apply(Mod, Fun, Args);
        _Buff ->
            util:apply(?app_key, Mod, Fun, Args)
    end.

get_channel_name(?say_channel_world) -> ?LS("世界");
get_channel_name(?say_channel_guild) -> ?LS("联盟");
get_channel_name(?say_channel_private) -> ?LS("私聊");
get_channel_name(?say_channel_subtitle) -> ?LS("弹幕");
get_channel_name(?say_channel_cross) -> ?LS("跨服");
get_channel_name(?say_channel_province) -> ?LS("同省");
get_channel_name(_) -> ?LS("未处理频道!").

%% 处理关键字
gen_keyword_str(Keywords) ->
    color:bin_join(Keywords, <<"|">>, <<>>).

%% 宠物数据日志 日志文件存放为[], 查看方法
%% {ok, L} = asn1rt:utf8_list_to_binary（L）,
%% util:cn(L).
pet_log(Pets) when is_list(Pets) ->
    string:join([util:to_list(pet_log(Pet)) || Pet <- Pets], "");
pet_log(#partner{id = Id, name = Name, bid = BaseId, lev = Lev,  exp = Exp, star = Star, star_step = StarStep, break_lev = BreakLev,
    group_attr = GroupAttr, all_attr = AllAttr, skills = Skills0, break_skills = BreakSkills0, artifacts = Artifacts}) ->
    Skills = unicode:characters_to_binary(string:join([?S("天赋技能ID:~w", [SkillId]) || SkillId <- Skills0], "</br>")),
    Fun =
    fun({_PosId, #item{id = IdT, base_id = BaseIdT, extra = Extra}}, Acc) ->
        ExtraSkill1 = case lists:keyfind(?item_extra_artiface_skill_1, 1, Extra) of
                          {_, ExtraSkillT1} -> ExtraSkillT1;
                          _ -> 0
                      end,
        ExtraSkill2 = case lists:keyfind(?item_extra_artiface_skill_2, 1, Extra) of
                          {_, ExtraSkillT2} -> ExtraSkillT2;
                          _ -> 0
                      end,
        [{IdT, BaseIdT, ExtraSkill1, ExtraSkill2}|Acc]
    end,
    ArtifactSkills = lists:foldl(Fun, [], Artifacts),
    Skills2 = unicode:characters_to_binary(string:join([?S("神器id:~w 神器bid:~w 神器技能1:~w  神器技能2:~w", [IdT, BaseIdT, ExtraSkill1, ExtraSkill2]) || {IdT, BaseIdT, ExtraSkill1, ExtraSkill2} <- ArtifactSkills], "</br>")),
    Skills3 = unicode:characters_to_binary(string:join([?S("突破技能位置:~w 技能:~w", [Pos, SkillIdT]) || {Pos, SkillIdT} <- BreakSkills0], "</br>")),
    AllAttrs = util:fbin(?LS("属性:~w"), [AllAttr]),
    GroupAttrs = util:fbin(?LS("成长属性:~w"), [GroupAttr]),
    Restore = unicode:characters_to_binary(string:join([?S("bid:~w", [BaseId]), ?S("star:~w", [Star]), ?S("break_lev:~w", [BreakLev]), ?S("lev:~w", [Lev])], "</br>")),
    util:flist("[~ts:~w:~w][等级:~w][经验:~w][星数:~w][星数子阶段:~w][突破次数:~w][天赋技能:~ts][神器技能:~ts][突破技能:~ts][总属性:~ts][成长属性:~ts][Restore:~ts]",
        [Name, Id, BaseId, Lev, Exp, Star, StarStep, BreakLev, Skills, Skills2, Skills3, AllAttrs, GroupAttrs, Restore]);
pet_log(_Pet) -> not_pet_record.

to_role_info_comments(Role = #role{id = RoleId, assets = Assets, power = Power,
    login = #login{login_time = LoginTime, logout_time = LogOutTime}, m_var = #m_var{last_acc_time = LastAccTime, acc_login_count = AccLogin, login_charge_count = LoginChargeCount, login_charge_num = LoginChargeNum, acc_charge_count = AccChargeCount, acc_days = AccDays, total_acc_time = TotalAccTime},
    m_dungeon = #m_dungeon{max_dun_id = DunId}, m_star_tower = #m_star_tower{max_tower = MaxTower}, m_endless = #m_endless{max_id = EndLessMaxId}, partner_bag = #partner_bag{partner_list = PL}, reg_time = RegTime}) ->
    PartnerNum = length([Star||#partner{star = Star}<-PL, Star >= 5]),
    ArenaRank = arena_lib:role_score(RoleId),
    Now = date:unixtime(),
    AddT = min(180, Now - LastAccTime),
    {_, BreakItemCount} = package:count(by_base_id, 10001, Role#role.p_bag),
    util:fbin("角色注册日期:~w|累计登录次数:~w|累计登录天数:~w|角色战力:~w|此次登录充值次数:~w|累计充值次数:~w|此次登录充值额度:~w|累计充值额度:~w|角色当前钻石量:~w|角色当前金币量:~w|角色当前英雄经验量:~w|角色当前进阶石量:~w|此次登录在线时长:~w|累计在线时长:~w|当前最大副本关卡ID:~w|当前最大试炼塔副本ID:~w|当前无尽试炼最大层数:~w|当前拥有5星及以上伙伴数:~w|当前竞技场积分:~w",
        [RegTime, AccLogin, AccDays, Power, LoginChargeCount, AccChargeCount, LoginChargeNum, Assets#assets.vip_exp, Assets#assets.gold, Assets#assets.coin, Assets#assets.hero_exp, BreakItemCount, AddT, TotalAccTime, DunId, MaxTower, EndLessMaxId, PartnerNum, ArenaRank]).
