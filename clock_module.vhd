library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity clock_module is
  Port (
    clk : in  std_logic;
    reset : in  std_logic;
    en_1K : in  std_logic;
    en_100 : in  std_logic;
    en_10 : in  std_logic;
    en_1 : in  std_logic;

    key_action_imp : in  std_logic;
    key_action_long : in std_logic;
    key_mode_imp : in  std_logic;
    key_minus_imp : in  std_logic;
    key_plus_imp : in  std_logic;
    key_plus_minus : in  std_logic;
    key_enable : in  std_logic;

    de_set : in  std_logic;
    de_dow : in  std_logic_vector (2 downto 0);
    de_day : in  std_logic_vector (5 downto 0);
    de_month : in  std_logic_vector (4 downto 0);
    de_year : in  std_logic_vector (7 downto 0);
    de_hour : in  std_logic_vector (5 downto 0);
    de_min : in  std_logic_vector (6 downto 0);

    led_alarm_act : out  std_logic;
    led_alarm_ring : out  std_logic;
    led_countdown_act : out  std_logic;
    led_countdown_ring : out  std_logic;
    led_switch_act : out  std_logic;
    led_switch_on : out  std_logic;

    lcd_en : out std_logic;
    lcd_rw : out std_logic;
    lcd_rs : out std_logic;
    lcd_data : out std_logic_vector(7 downto 0)
  );
end clock_module;

architecture Behavioral of clock_module is

  constant LINE_LEN : integer := 20;
  constant SPACE    : std_logic_vector(7 downto 0) := x"20";
  constant STAR     : std_logic_vector(7 downto 0) := x"2A";  -- '*'

  -- Page IDs (3 bits for 7 pages)
  constant PAGE_TIME_C      : std_logic_vector(2 downto 0) := "000";
  constant PAGE_DATE_C      : std_logic_vector(2 downto 0) := "001";
  constant PAGE_ALARM_C     : std_logic_vector(2 downto 0) := "010";
  constant PAGE_SW_ON_C     : std_logic_vector(2 downto 0) := "011";
  constant PAGE_SW_OFF_C    : std_logic_vector(2 downto 0) := "100";
  constant PAGE_COUNTDOWN_C : std_logic_vector(2 downto 0) := "101";
  constant PAGE_STOPWATCH_C : std_logic_vector(2 downto 0) := "110";

  -- RTC outputs
  signal rtc_sec_s    : std_logic_vector(6 downto 0);
  signal rtc_min_s    : std_logic_vector(6 downto 0);
  signal rtc_hour_s   : std_logic_vector(5 downto 0);
  signal rtc_day_s    : std_logic_vector(5 downto 0);
  signal rtc_dow_s    : std_logic_vector(2 downto 0);
  signal rtc_month_s  : std_logic_vector(4 downto 0);
  signal rtc_year_s   : std_logic_vector(7 downto 0);
  signal minute_roll_s : std_logic;

  -- Time/Date display outputs
  signal disp_time_s : std_logic;
  signal disp_date_s : std_logic;
  signal dcf_tag_s   : std_logic;

  -- show_date driven by global page_id (Solution A)
  signal show_date_s : std_logic := '0';

  -- Global FSM outputs
  signal page_id_s     : std_logic_vector(2 downto 0);  -- 3 bits for 7 pages
  signal gate_alarm_s  : std_logic;
  signal gate_sw_s     : std_logic;
  signal gate_sw_on_s  : std_logic;
  signal gate_sw_off_s : std_logic;
  signal gate_countdown_s : std_logic;
  signal frame_tick_s  : std_logic;

  -- Alarm module signals
  signal alarm_ring_s : std_logic;
  signal alarm_act_s  : std_logic;
  signal snooze_s     : std_logic;

  signal alarm_set_hr_s  : std_logic_vector(5 downto 0);
  signal alarm_set_min_s : std_logic_vector(6 downto 0);

  -- Gated keys for alarm module
  signal key_enable_alarm     : std_logic;
  signal key_plus_minus_alarm : std_logic;
  signal key_act_imp_alarm    : std_logic;
  signal key_act_long_alarm   : std_logic;

  -- Stopwatch signals + gated keys
  signal sw_running_s   : std_logic;
  signal sw_freeze_s    : std_logic;

  signal sw_hund_s : std_logic_vector(6 downto 0);
  signal sw_sec_s  : std_logic_vector(5 downto 0);
  signal sw_min_s  : std_logic_vector(5 downto 0);
  signal sw_hour_s : std_logic_vector(4 downto 0);

  signal fr_hund_s : std_logic_vector(6 downto 0);
  signal fr_sec_s  : std_logic_vector(5 downto 0);
  signal fr_min_s  : std_logic_vector(5 downto 0);
  signal fr_hour_s : std_logic_vector(4 downto 0);

  signal key_action_sw : std_logic;
  signal key_mode_sw   : std_logic;
  signal key_plus_sw   : std_logic;
  signal key_minus_sw  : std_logic;
  
  -- Registered gate signal for proper synchronization
  signal gate_sw_reg   : std_logic := '0';

  -- LCD text lines (packed)
  signal line0_s : std_logic_vector(8*LINE_LEN-1 downto 0);
  signal line1_s : std_logic_vector(8*LINE_LEN-1 downto 0);
  signal line2_s : std_logic_vector(8*LINE_LEN-1 downto 0);
  signal line3_s : std_logic_vector(8*LINE_LEN-1 downto 0);

  -- Helper: convert 4-bit BCD digit to ASCII '0'..'9'
  function bcd_digit_to_ascii(d : std_logic_vector(3 downto 0)) return std_logic_vector is
    variable v : integer;
  begin
    v := to_integer(unsigned(d));
    return std_logic_vector(to_unsigned(48 + v, 8));
  end function;

  -- Helper: 0..99 (binary) -> two ASCII chars packed [15:8][7:0]
  function int_to_2ascii(v : integer) return std_logic_vector is
    variable vv   : integer := v;
    variable tens : integer;
    variable ones : integer;
    variable outv : std_logic_vector(15 downto 0);
  begin
    if vv < 0 then vv := 0; end if;
    if vv > 99 then vv := 99; end if;
    tens := vv / 10;
    ones := vv mod 10;
    outv(15 downto 8) := std_logic_vector(to_unsigned(48 + tens, 8));
    outv(7 downto 0)  := std_logic_vector(to_unsigned(48 + ones, 8));
    return outv;
  end function;

  -- Helper: map DOW 0..6 to 3 letters
  function dow_to_3ascii(dow : std_logic_vector(2 downto 0)) return std_logic_vector is
    variable di : integer := to_integer(unsigned(dow));
    variable outv : std_logic_vector(23 downto 0);
  begin
    case di is
      when 0 => outv := x"53554E"; -- "SUN"
      when 1 => outv := x"4D4F4E"; -- "MON"
      when 2 => outv := x"545545"; -- "TUE"
      when 3 => outv := x"574544"; -- "WED"
      when 4 => outv := x"544855"; -- "THU"
      when 5 => outv := x"465249"; -- "FRI"
      when others => outv := x"534154"; -- "SAT"
    end case;
    return outv;
  end function;

begin

  ------------------------------------------------------------------------------
  -- RTC (timekeeper)
  ------------------------------------------------------------------------------
  u_rtc : entity work.rtc_clock
    port map(
      clk             => clk,
      reset           => reset,
      en_1            => en_1,

      de_set          => de_set,
      de_dow          => de_dow,
      de_day          => de_day,
      de_month        => de_month,
      de_year         => de_year,
      de_hour         => de_hour,
      de_min          => de_min,

      rtc_sec         => rtc_sec_s,
      rtc_min         => rtc_min_s,
      rtc_hour        => rtc_hour_s,
      rtc_day         => rtc_day_s,
      rtc_dow         => rtc_dow_s,
      rtc_month       => rtc_month_s,
      rtc_year        => rtc_year_s,

      minute_rollover => minute_roll_s
    );

  ------------------------------------------------------------------------------
  -- Global FSM (Mode router / gating)
  ------------------------------------------------------------------------------
  u_global : entity work.global_fsm
    port map(
      clk                    => clk,
      reset                  => reset,
      en_1                   => en_1,
      en_10                  => en_10,

      key_mode_imp           => key_mode_imp,
      key_plus_minus         => key_plus_minus,
      key_action_imp         => key_action_imp,
      key_action_long        => key_action_long,
      key_plus_imp           => key_plus_imp,
      key_minus_imp          => key_minus_imp,
      key_enable             => key_enable,

      date_timeout           => '0',

      alarm_set              => alarm_act_s,
      alarm_ring             => alarm_ring_s,

      page_id                => page_id_s,
      gate_alarm_inputs      => gate_alarm_s,
      gate_stopwatch_inputs  => gate_sw_s,
      gate_sw_on_inputs      => gate_sw_on_s,
      gate_sw_off_inputs     => gate_sw_off_s,
      gate_countdown_inputs  => gate_countdown_s,
      frame_tick             => frame_tick_s
    );

  ------------------------------------------------------------------------------
  -- show_date derived from page_id
  ------------------------------------------------------------------------------
  show_date_s <= '1' when page_id_s = PAGE_DATE_C else '0';

  ------------------------------------------------------------------------------
  -- Time/Date display selector (NO Mode inside)
  ------------------------------------------------------------------------------
  u_time_date : entity work.time_date_disp
    port map(
      clk             => clk,
      reset           => reset,
      show_date       => show_date_s,
      de_set          => de_set,
      minute_rollover => minute_roll_s,
      disp_time       => disp_time_s,
      disp_date       => disp_date_s,
      dcf_tag         => dcf_tag_s
    );

  ------------------------------------------------------------------------------
  -- Gate keys into alarm module
  -- NOTE: Action key (imp and long) should work when alarm is ringing/snoozing
  --       so user can snooze (short press) or stop (long press) from any page
  ------------------------------------------------------------------------------
  key_enable_alarm     <= key_enable      and gate_alarm_s;
  key_plus_minus_alarm <= key_plus_minus  and gate_alarm_s;
  key_act_imp_alarm    <= key_action_imp  when (gate_alarm_s = '1' or alarm_ring_s = '1' or snooze_s = '1') else '0';
  key_act_long_alarm   <= key_action_long; -- NOT gated - works from any page

  ------------------------------------------------------------------------------
  -- Alarm module (uses RTC time)
  ------------------------------------------------------------------------------
  u_alarm : entity work.alarm_main_module
    port map(
      clk            => clk,
      reset          => reset,
      en_1           => en_1,
      en_10          => en_10,

      actual_hr      => rtc_hour_s,
      actual_min     => rtc_min_s,
      actual_sec     => rtc_sec_s,

      alarm_edit_mode=> gate_alarm_s,
      key_enable     => key_enable_alarm,
      key_plus_minus => key_plus_minus_alarm,
      key_act_imp    => key_act_imp_alarm,
      key_act_long   => key_act_long_alarm,

      led_alarm_ring => alarm_ring_s,
      led_alarm_act  => alarm_act_s,
      snooze_act     => snooze_s,
      set_hr         => alarm_set_hr_s,
      set_min        => alarm_set_min_s
    );

  ------------------------------------------------------------------------------
  -- Register the gate signal for proper synchronization with key impulses
  ------------------------------------------------------------------------------
  process(clk)
  begin
    if rising_edge(clk) then
      if reset = '1' then
        gate_sw_reg <= '0';
      else
        gate_sw_reg <= gate_sw_s;
      end if;
    end if;
  end process;

  ------------------------------------------------------------------------------
  -- Stopwatch key signals  
  -- Use REGISTERED gate signal to ensure proper timing with key impulses
  ------------------------------------------------------------------------------
  key_action_sw <= key_action_imp and gate_sw_reg;
  key_mode_sw   <= key_mode_imp   and gate_sw_reg;
  key_plus_sw   <= key_plus_imp   and gate_sw_reg;
  key_minus_sw  <= key_minus_imp  and gate_sw_reg;

  ------------------------------------------------------------------------------
  -- Stopwatch module
  ------------------------------------------------------------------------------
  u_sw : entity work.stop_watch
    port map(
      clk            => clk,
      reset          => reset,
      en_100         => en_100,

      key_action_imp => key_action_sw,
      key_mode_imp   => key_mode_sw,
      key_plus_imp   => key_plus_sw,
      key_minus_imp  => key_minus_sw,

      sw_running     => sw_running_s,
      sw_freeze_on   => sw_freeze_s,

      sw_hund        => sw_hund_s,
      sw_sec         => sw_sec_s,
      sw_min         => sw_min_s,
      sw_hour        => sw_hour_s,

      fr_hund        => fr_hund_s,
      fr_sec         => fr_sec_s,
      fr_min         => fr_min_s,
      fr_hour        => fr_hour_s
    );

  ------------------------------------------------------------------------------
  -- Build LCD lines (combinational)
  -- Layout per spec:
  -- Line 0: "         Time:      " (always shows "Time:" label)
  -- Line 1: "A    HH:MM:SS  DCF S" (A at 0, time, DCF, S at 19)
  -- Line 2: "*    <mode label>  *" (* at 0 and 19 if active, mode-specific label)
  -- Line 3: "<mode data>         " (mode-specific data like alarm time, stopwatch, etc)
  ------------------------------------------------------------------------------
  process(page_id_s, rtc_hour_s, rtc_min_s, rtc_sec_s, dcf_tag_s,
          rtc_dow_s, rtc_day_s, rtc_month_s, rtc_year_s,
          sw_freeze_s, fr_hour_s, fr_min_s, fr_sec_s, fr_hund_s,
          sw_hour_s, sw_min_s, sw_sec_s, sw_hund_s, sw_running_s,
          alarm_act_s, snooze_s, alarm_set_hr_s, alarm_set_min_s)
          
    variable l0 : std_logic_vector(8*LINE_LEN-1 downto 0);
    variable l1 : std_logic_vector(8*LINE_LEN-1 downto 0);
    variable l2 : std_logic_vector(8*LINE_LEN-1 downto 0);
    variable l3 : std_logic_vector(8*LINE_LEN-1 downto 0);

    variable dow3   : std_logic_vector(23 downto 0);

    variable a2     : std_logic_vector(15 downto 0);
    variable b2     : std_logic_vector(15 downto 0);
    variable c2     : std_logic_vector(15 downto 0);
    variable d2     : std_logic_vector(15 downto 0);

    variable show_h : integer;
    variable show_m : integer;
    variable show_s : integer;
    variable show_hu: integer;
  begin
    -- init all lines to spaces
    l0 := (others => '0');
    l1 := (others => '0');
    l2 := (others => '0');
    l3 := (others => '0');

    for i in 0 to LINE_LEN-1 loop
      l0(i*8+7 downto i*8) := SPACE;
      l1(i*8+7 downto i*8) := SPACE;
      l2(i*8+7 downto i*8) := SPACE;
      l3(i*8+7 downto i*8) := SPACE;
    end loop;

    --------------------------------------------------------------------------
    -- LINE 0: Always shows "Time:" label centered
    -- "         Time:      "
    --  0123456789...
    --------------------------------------------------------------------------
    if page_id_s = PAGE_SW_ON_C then
    
    l0(8*8+7 downto 8*8) := x"4F"; -- 'O'
    l0(9*8+7 downto 9*8) := x"6E"; -- 'n'
    l0(10*8+7 downto 10*8) := x"3A"; -- ':'
    
    elsif page_id_s = PAGE_SW_OFF_C then
    
    l0(8*8+7 downto 8*8) := x"4F"; -- 'O'
    l0(9*8+7 downto 9*8) := x"6E"; -- 'n'
    l0(10*8+7 downto 10*8) := x"3A"; -- ':'

    else
    l0(7*8+7  downto 7*8)  := x"54"; -- 'T'
    l0(8*8+7 downto 8*8) := x"69"; -- 'i'
    l0(9*8+7 downto 9*8) := x"6D"; -- 'm'
    l0(10*8+7 downto 10*8) := x"65"; -- 'e'
    l0(11*8+7 downto 11*8) := x"3A"; -- ':'
    end if;
    --------------------------------------------------------------------------
    -- LINE 1: "A    HH:MM:SS  DCF S"
    -- A at position 0, Time HH:MM:SS, DCF indicator, S at position 19
    --------------------------------------------------------------------------
    -- 'A' for Alarm indicator at position 0
    l1(0*8+7 downto 0*8) := x"41"; -- 'A'
    
    if page_id_s = PAGE_SW_ON_C then
      -- Time Switch ON reset value: 00:03:00
      l1(5*8+7 downto 5*8)  := x"30"; -- '0'
      l1(6*8+7 downto 6*8)  := x"30"; -- '0'
      l1(7*8+7 downto 7*8)  := x"3A"; -- ':'
      l1(8*8+7 downto 8*8)  := x"30"; -- '0'
      l1(9*8+7 downto 9*8)  := x"33"; -- '3'
      l1(10*8+7 downto 10*8) := x"3A"; -- ':'
      l1(11*8+7 downto 11*8) := x"30"; -- '0'
      l1(12*8+7 downto 12*8) := x"30"; -- '0'
      
    elsif page_id_s = PAGE_SW_OFF_C then
      -- Time Switch ON reset value: 00:03:00
      l1(5*8+7 downto 5*8)  := x"30"; -- '0'
      l1(6*8+7 downto 6*8)  := x"30"; -- '0'
      l1(7*8+7 downto 7*8)  := x"3A"; -- ':'
      l1(8*8+7 downto 8*8)  := x"30"; -- '0'
      l1(9*8+7 downto 9*8)  := x"33"; -- '3'
      l1(10*8+7 downto 10*8) := x"3A"; -- ':'
      l1(11*8+7 downto 11*8) := x"30"; -- '0'
      l1(12*8+7 downto 12*8) := x"30"; -- '0'
      
    else  
    -- Time display: HH:MM:SS starting at position 5
    l1(5*8+7 downto 5*8) := bcd_digit_to_ascii("00" & rtc_hour_s(5 downto 4));
    l1(6*8+7 downto 6*8) := bcd_digit_to_ascii(rtc_hour_s(3 downto 0));
    l1(7*8+7 downto 7*8) := x"3A"; -- ':'

    l1(8*8+7 downto 8*8) := bcd_digit_to_ascii('0' & rtc_min_s(6 downto 4));
    l1(9*8+7 downto 9*8) := bcd_digit_to_ascii(rtc_min_s(3 downto 0));
    l1(10*8+7 downto 10*8) := x"3A"; -- ':'

    l1(11*8+7 downto 11*8) := bcd_digit_to_ascii('0' & rtc_sec_s(6 downto 4));
    l1(12*8+7 downto 12*8) := bcd_digit_to_ascii(rtc_sec_s(3 downto 0));
    end if;

    -- DCF indicator at position 14-16
    if dcf_tag_s = '1' then
      l1(14*8+7 downto 14*8) := x"44"; -- 'D'
      l1(15*8+7 downto 15*8) := x"43"; -- 'C'
      l1(16*8+7 downto 16*8) := x"46"; -- 'F'
    end if;
    
    -- 'S' for Switch indicator at position 19
    l1(19*8+7 downto 19*8) := x"53"; -- 'S'

    --------------------------------------------------------------------------
    -- LINE 2: Mode label with * indicators
    -- Position 0: * if alarm active, Z if snooze
    -- Position 19: * if switch active (not implemented)
    -- Center: Mode-specific label
    --------------------------------------------------------------------------
    
    -- Alarm status indicator at position 0
    if snooze_s = '1' then
      l2(0*8+7 downto 0*8) := x"5A"; -- 'Z' for snooze
    elsif alarm_act_s = '1' then
      l2(0*8+7 downto 0*8) := STAR;  -- '*' for active
    end if;
    
    -- Switch status indicator at position 19 (placeholder)
    -- l2(19*8+7 downto 19*8) := STAR; -- '*' if switch active

    -- Mode-specific label on LINE 2
    if page_id_s = PAGE_TIME_C then
      -- No additional label needed for time mode
      null;

    elsif page_id_s = PAGE_DATE_C then
      -- Line 2: "       Date:        " (moved 2 positions right)
      l2(7*8+7 downto 7*8)   := x"44"; -- 'D'
      l2(8*8+7 downto 8*8)   := x"61"; -- 'a'
      l2(9*8+7 downto 9*8)   := x"74"; -- 't'
      l2(10*8+7 downto 10*8) := x"65"; -- 'e'
      l2(11*8+7 downto 11*8) := x"3A"; -- ':'
      -- Date value moved to Line 3;

    elsif page_id_s = PAGE_ALARM_C then
      -- "     Alarm:         "
      l2(6*8+7 downto 6*8)  := x"41"; -- 'A'
      l2(7*8+7 downto 7*8)  := x"6C"; -- 'l'
      l2(8*8+7 downto 8*8)  := x"61"; -- 'a'
      l2(9*8+7 downto 9*8)  := x"72"; -- 'r'
      l2(10*8+7 downto 10*8)  := x"6D"; -- 'm'
      l2(11*8+7 downto 11*8) := x"3A"; -- ':'

    elsif page_id_s = PAGE_STOPWATCH_C then
      -- "     Stop  Watch:   "
      l2(3*8+7 downto 3*8)  := x"53"; -- 'S'
      l2(4*8+7 downto 4*8)  := x"74"; -- 't'
      l2(5*8+7 downto 5*8)  := x"6F"; -- 'o'
      l2(6*8+7 downto 6*8)  := x"70"; -- 'p'
      -- space at 7
      l2(8*8+7 downto 8*8)  := x"57"; -- 'W'
      l2(9*8+7 downto 9*8)  := x"61"; -- 'a'
      l2(10*8+7 downto 10*8) := x"74"; -- 't'
      l2(11*8+7 downto 11*8) := x"63"; -- 'c'
      l2(12*8+7 downto 12*8) := x"68"; -- 'h'
      l2(13*8+7 downto 13*8) := x"3A"; -- ':'
      
    

    elsif page_id_s = PAGE_SW_ON_C then
      -- "     Sw On:         " (Time Switch ON time setting)
      l2(8*8+7 downto 8*8)  := x"4F"; -- 'O'
      l2(9*8+7 downto 9*8)  := x"66"; -- 'f'
      l2(10*8+7 downto 10*8) := x"66"; -- 'f'
      l2(11*8+7 downto 11*8) := x"3A"; -- ':'

    elsif page_id_s = PAGE_SW_OFF_C then
      -- "       Off:        " (Time Switch OFF time setting)
      l2(8*8+7 downto 8*8)  := x"4F"; -- 'O'
      l2(9*8+7 downto 9*8)  := x"66"; -- 'f'
      l2(10*8+7 downto 10*8) := x"66"; -- 'f'
      l2(11*8+7 downto 11*8) := x"3A"; -- ':'

    elsif page_id_s = PAGE_COUNTDOWN_C then
      -- "     CntDwn:        " (Countdown Timer)
    l2(6*8+7 downto 6*8)  := x"54"; -- 'T'
    l2(7*8+7 downto 7*8) := x"69"; -- 'i'
    l2(8*8+7 downto 8*8) := x"6D"; -- 'm'
    l2(9*8+7 downto 9*8) := x"65"; -- 'e'
    l2(10*8+7 downto 10*8) := x"72"; -- 'r'
    l2(11*8+7 downto 11*8) := x"3A"; -- ':'
      
      
    end if;
  -- Running indicator
      if sw_running_s = '1' then
        l2(1*8+7 downto 1*8) := STAR; -- '*' running indicator
      end if;
    --------------------------------------------------------------------------
    -- LINE 3: Mode-specific data
    --------------------------------------------------------------------------
    if page_id_s = PAGE_TIME_C then
      -- Empty for time mode
      null;

    elsif page_id_s = PAGE_DATE_C then
      -- Show "Sat DD/MM/YY" on Line 3
      dow3 := dow_to_3ascii(rtc_dow_s);
      -- DOW at positions 0-2
      l3(4*8+7 downto 4*8) := dow3(23 downto 16);
      l3(5*8+7 downto 5*8) := dow3(15 downto 8);
      l3(6*8+7 downto 6*8) := dow3(7 downto 0);
      -- DD/MM/YY at positions 4-11
      l3(8*8+7 downto 8*8) := bcd_digit_to_ascii("00" & rtc_day_s(5 downto 4));
      l3(9*8+7 downto 9*8) := bcd_digit_to_ascii(rtc_day_s(3 downto 0));
      l3(10*8+7 downto 10*8) := x"2F"; -- '/'
      l3(11*8+7 downto 11*8) := bcd_digit_to_ascii("000" & rtc_month_s(4 downto 4));
      l3(12*8+7 downto 12*8) := bcd_digit_to_ascii(rtc_month_s(3 downto 0));
      l3(13*8+7 downto 13*8) := x"2F"; -- '/'
      l3(14*8+7 downto 14*8) := bcd_digit_to_ascii(rtc_year_s(7 downto 4));
      l3(15*8+7 downto 15*8) := bcd_digit_to_ascii(rtc_year_s(3 downto 0));

    elsif page_id_s = PAGE_ALARM_C then
      -- Show alarm time "     HH:MM          "
      l3(7*8+7 downto 7*8) := bcd_digit_to_ascii("00" & alarm_set_hr_s(5 downto 4));
      l3(8*8+7 downto 8*8) := bcd_digit_to_ascii(alarm_set_hr_s(3 downto 0));
      l3(9*8+7 downto 9*8) := x"3A"; -- ':'
      l3(10*8+7 downto 10*8) := bcd_digit_to_ascii('0' & alarm_set_min_s(6 downto 4));
      l3(11*8+7 downto 11*8) := bcd_digit_to_ascii(alarm_set_min_s(3 downto 0));

    elsif page_id_s = PAGE_STOPWATCH_C then
      -- Show stopwatch time "Lap  HH:MM:SS.hh    " or "     HH:MM:SS.hh    "
      
      -- Choose live vs freeze values
      if sw_freeze_s = '1' then
        show_h  := to_integer(unsigned(fr_hour_s));
        show_m  := to_integer(unsigned(fr_min_s));
        show_s  := to_integer(unsigned(fr_sec_s));
        show_hu := to_integer(unsigned(fr_hund_s));
        -- Show "Lap" at start
        l3(0*8+7 downto 0*8) := x"4C"; -- 'L'
        l3(1*8+7 downto 1*8) := x"61"; -- 'a'
        l3(2*8+7 downto 2*8) := x"70"; -- 'p'
      else
        show_h  := to_integer(unsigned(sw_hour_s));
        show_m  := to_integer(unsigned(sw_min_s));
        show_s  := to_integer(unsigned(sw_sec_s));
        show_hu := to_integer(unsigned(sw_hund_s));
      end if;

      a2 := int_to_2ascii(show_h);
      b2 := int_to_2ascii(show_m);
      c2 := int_to_2ascii(show_s);
      d2 := int_to_2ascii(show_hu);

      -- HH:MM:SS.hh starting at position 5
      l3(4*8+7 downto 4*8) := a2(15 downto 8);
      l3(5*8+7 downto 5*8) := a2(7 downto 0);
      l3(6*8+7 downto 6*8) := x"3A"; -- ':'

      l3(7*8+7 downto 7*8) := b2(15 downto 8);
      l3(8*8+7 downto 8*8) := b2(7 downto 0);
      l3(9*8+7 downto 9*8) := x"3A"; -- ':'

      l3(10*8+7 downto 10*8) := c2(15 downto 8);
      l3(11*8+7 downto 11*8) := c2(7 downto 0);
      l3(12*8+7 downto 12*8) := x"2E"; -- '.'

      l3(13*8+7 downto 13*8) := d2(15 downto 8);
      l3(14*8+7 downto 14*8) := d2(7 downto 0);

    

    elsif page_id_s = PAGE_SW_OFF_C then
      -- Time Switch OFF reset value: 00:09:00
      l3(5*8+7 downto 5*8)  := x"30"; -- '0'
      l3(6*8+7 downto 6*8)  := x"30"; -- '0'
      l3(7*8+7 downto 7*8)  := x"3A"; -- ':'
      l3(8*8+7 downto 8*8)  := x"30"; -- '0'
      l3(9*8+7 downto 9*8)  := x"39"; -- '9'
      l3(10*8+7 downto 10*8) := x"3A"; -- ':'
      l3(11*8+7 downto 11*8) := x"30"; -- '0'
      l3(12*8+7 downto 12*8) := x"30"; -- '0'
      
    elsif page_id_s = PAGE_SW_ON_C then
      -- Time Switch OFF reset value: 00:09:00
      l3(5*8+7 downto 5*8)  := x"30"; -- '0'
      l3(6*8+7 downto 6*8)  := x"30"; -- '0'
      l3(7*8+7 downto 7*8)  := x"3A"; -- ':'
      l3(8*8+7 downto 8*8)  := x"30"; -- '0'
      l3(9*8+7 downto 9*8)  := x"39"; -- '9'
      l3(10*8+7 downto 10*8) := x"3A"; -- ':'
      l3(11*8+7 downto 11*8) := x"30"; -- '0'
      l3(12*8+7 downto 12*8) := x"30"; -- '0'

    elsif page_id_s = PAGE_COUNTDOWN_C then
      -- Countdown reset value: 00:07:30
      l3(5*8+7 downto 5*8)  := x"30"; -- '0'
      l3(6*8+7 downto 6*8)  := x"30"; -- '0'
      l3(7*8+7 downto 7*8)  := x"3A"; -- ':'
      l3(8*8+7 downto 8*8)  := x"30"; -- '0'
      l3(9*8+7 downto 9*8)  := x"37"; -- '7'
      l3(10*8+7 downto 10*8) := x"3A"; -- ':'
      l3(11*8+7 downto 11*8) := x"33"; -- '3'
      l3(12*8+7 downto 12*8) := x"30"; -- '0'

    end if;

    line0_s <= l0;
    line1_s <= l1;
    line2_s <= l2;
    line3_s <= l3;
  end process;

  ------------------------------------------------------------------------------
  -- LCD controller (4-line)
  ------------------------------------------------------------------------------
  u_lcd : entity work.lcd_ctrl
    generic map(
      LINE_LEN => LINE_LEN
    )
    port map(
      clk      => clk,
      reset    => reset,
      line0    => line0_s,
      line1    => line1_s,
      line2    => line2_s,
      line3    => line3_s,
      lcd_en   => lcd_en,
      lcd_rw   => lcd_rw,
      lcd_rs   => lcd_rs,
      lcd_data => lcd_data
    );

  ------------------------------------------------------------------------------
  -- Drive top-level LEDs
  ------------------------------------------------------------------------------
  led_alarm_act      <= alarm_act_s;
  led_alarm_ring     <= alarm_ring_s;

  led_countdown_act  <= '0';
  led_countdown_ring <= '0';
  led_switch_act     <= '0';
  led_switch_on      <= '0';

end Behavioral;
